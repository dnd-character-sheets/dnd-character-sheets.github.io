// typeset-worker.js -- typeset character sheets from YAML, in a Web Worker
//
// Message in: { yaml }.  Messages out: { status } while working, then
// either { pdf: Blob, timings } or { failure, timings }.  A failure lists
// the programs run, in order, as { program, output, lackedFont }: program
// is 'charsheet', 'tex' (TeX, and xdvipdfmx after XeTeX), or 'typesetter'
// (this worker, which failed); output is the program's console output;
// lackedFont says whether TeX failed for want of a font.  The engines and
// files load once, when the worker starts, and serve every request;
// each format loads when a sheet first needs it, and the extra fonts when
// TeX first fails for want of a font.
//
// Every file NAME this worker loads is served gzipped, so that it
// downloads compressed from any server, under the name that
// manifest.json gives, which includes a hash of its contents: browsers
// may cache it indefinitely, and engines and formats from different
// builds never meet.  The worker asks the server about manifest.json
// every time it starts, and gunzips each file unless the server has.

'use strict';

const say = status => postMessage({ status });

const manifest = fetch('manifest.json', { cache: 'no-cache' }).then(response => {
  if (!response.ok) throw new Error(`manifest.json: ${response.status} ${response.statusText}`);
  return response.json();
});

// contents(NAME): a stream of NAME's bytes
async function contents(name) {
  const response = await fetch((await manifest)[name]);
  if (!response.ok) throw new Error(`${name}: ${response.status} ${response.statusText}`);
  return response.headers.has('Content-Encoding') ? response.body
                                                  : response.body.pipeThrough(new DecompressionStream('gzip'));
}

// fetched(NAME): the bytes of NAME
async function fetched(name) {
  return new Uint8Array(await new Response(await contents(name)).arrayBuffer());
}

// compiled(NAME): the WebAssembly module in NAME, compiled as it downloads
async function compiled(name) {
  const wasm = new Response(await contents(name), { headers: { 'Content-Type': 'application/wasm' } });
  return WebAssembly.compileStreaming(wasm);
}

// imported(NAME): runs the script NAME
async function imported(name) {
  const url = URL.createObjectURL(new Blob([await fetched(name)], { type: 'text/javascript' }));
  importScripts(url);
  URL.revokeObjectURL(url);
}

// untarred(TAR): the regular files in a ustar archive, as [path, bytes] pairs
function untarred(tar) {
  const files = [];
  const field = (o, n) => new TextDecoder().decode(tar.subarray(o, o + n)).replace(/\0[^]*$/, '');
  for (let o = 0; o + 512 <= tar.length && tar[o] !== 0; ) {
    const size = parseInt(field(o + 124, 12), 8);
    const path = [field(o + 345, 155), field(o, 100)].filter(s => s).join('/').replace(/^\.\//, '');
    if ('0\0'.includes(String.fromCharCode(tar[o + 156]))) files.push([path, tar.subarray(o + 512, o + 512 + size)]);
    o += 512 + Math.ceil(size / 512) * 512;
  }
  return files;
}

const formats = {};   // engine -> promise of its format
const format = engine => formats[engine] ??= fetched(`charsheet-${engine}.fmt`);

const started = performance.now();
const assets = (async () => {
  say('loading');
  format('xetex');   // most sheets are typeset by XeTeX
  const [busytexModule, luaModule, charsheet, core] = await Promise.all([
    compiled('busytex.wasm'), compiled('lua.wasm'), fetched('charsheet.lua'), fetched('core.tar'),
    imported('busytex.js'), imported('lua.js'),
  ]);
  return { busytexModule, luaModule, charsheet, files: untarred(core), extras: null,
           loaded: performance.now() - started };
})();

// an Emscripten module made by FACTORY from compiled MODULE, collecting its output in LOG
function instance(factory, module, log, extra = {}) {
  return factory({
    noInitialRun: true,
    instantiateWasm(imports, done) { WebAssembly.instantiate(module, imports).then(i => done(i)); return {}; },
    print: s => log.push(s), printErr: s => log.push(s),
    ...extra,
  });
}

// write each [path, bytes] in FILES under / in FS
function install(FS, files) {
  for (const [path, bytes] of files) {
    FS.mkdirTree('/' + path.replace(/\/[^/]*$/, ''));
    FS.writeFile('/' + path, bytes);
  }
}

// the TeX that charsheet makes from YAML, or null; output goes to LOG
async function sheetTeX(a, yaml, log) {
  const lua = await instance(createLua, a.luaModule, log);
  lua.FS.mkdirTree('/charsheet/bin');
  lua.FS.writeFile('/charsheet/bin/charsheet', a.charsheet);
  install(lua.FS, a.files.filter(([p]) => /^charsheet\/(templates\/.*\.tex|lib\/lua\/.*\.lua)$/.test(p)));
  lua.FS.mkdirTree('/work');
  lua.FS.writeFile('/work/sheet.yaml', yaml);
  const status = lua.callMain(['/charsheet/bin/charsheet', '-wasm', '-o', '/work/sheet.tex', '/work/sheet.yaml']);
  return status === 0 ? lua.FS.readFile('/work/sheet.tex') : null;
}

// the PDF that TeX makes from TEX, or null; output goes to LOG
async function sheetPDF(a, tex, log) {
  const engine = tex.some(b => b >= 0x80) ? 'xetex' : 'pdftex';   // as bin/charsheet chooses
  const tx = await instance(busytex, a.busytexModule, log, {
    thisProgram: '/bin/busytex',
    preRun: [M => Object.assign(M.ENV, {   // the environment is fixed at startup
      TEXMFCNF: '/texmf/web2c', TEXMF: '/texmf', TEXMFDBS: '', TEXMFVAR: '/tmp/texmf-var',
      TEXINPUTS: '.:/charsheet/templates//:', TEXFORMATS: '/formats',
      FONTCONFIG_PATH: '/texmf/fonts/conf',
    })],
  });
  const FS = tx.FS;
  FS.mkdirTree('/bin'); FS.writeFile('/bin/busytex', '');   // kpathsea looks for the program's directory
  install(FS, a.files);
  if (a.extras) install(FS, a.extras);
  FS.mkdirTree('/formats'); FS.writeFile(`/formats/charsheet-${engine}.fmt`, await format(engine));
  FS.mkdirTree('/work'); FS.chdir('/work');
  FS.writeFile('/work/sheet.tex', tex);
  const flags = ['-interaction=nonstopmode', '-halt-on-error', '-no-shell-escape'];
  const runs = {
    pdftex: [['pdftex', '-progname=pdflatex', '-fmt=charsheet-pdftex', ...flags, 'sheet.tex']],
    xetex: [['xetex', '-progname=xelatex', '-fmt=charsheet-xetex', ...flags, '-no-pdf', 'sheet.tex'],
            ['xdvipdfmx', '-q', '-o', 'sheet.pdf', 'sheet.xdv']],
  }[engine];
  const failed = runs.some(args => tx.callMain(args) !== 0);
  return !failed && FS.analyzePath('/work/sheet.pdf').exists ? FS.readFile('/work/sheet.pdf') : null;
}

// TeX's, kpathsea's, and xdvipdfmx's messages about a missing font file
const missingFont = new RegExp([
  /cannot open .*(font|encoding) file/, /^! Font .* not loadable/,
  /fontspec Error: The font .* cannot be found/, /Cannot proceed without .*font/,
  /Could not locate a virtual\/physical font/, /mktextfm|mktexpk/,
].map(r => r.source).join('|'), 'm');

// the console output in LOG, without the Emscripten runtime's remark on exiting,
// and with lines that TeX broke at 79 characters joined if JOINED
const consoleText = (log, joined) => {
  const text = log.filter(s => !/^program exited \(with status/.test(s)).join('\n');
  return joined ? text.replace(/^(.{79})\n/gm, '$1') : text;
};

// Requests run one at a time, in order.
let queue = Promise.resolve();
onmessage = ({ data }) => { queue = queue.then(() => typeset(data.yaml)); };

// An engine may throw outside any promise chain; crash fails the current request.
let crash = () => {};
addEventListener('error', e => crash(e.error || e.message));
addEventListener('unhandledrejection', e => crash(e.reason));

async function typeset(yaml) {
  const timings = {};
  const runs = [];   // { program, log, lackedFont } for each program run
  const crashed = new Promise((_, reject) => { crash = reject; });
  const failure = () => runs.map(r => ({ program: r.program, output: consoleText(r.log), lackedFont: !!r.lackedFont }));
  try {
    const pdf = await Promise.race([result(yaml, runs, timings), crashed]);
    postMessage(pdf ? { pdf: new Blob([pdf], { type: 'application/pdf' }), timings } : { failure: failure(), timings });
  } catch (e) {
    runs.push({ program: 'typesetter', log: [String(e && e.stack || e)] });
    postMessage({ failure: failure(), timings });
  }
}

// the PDF typeset from YAML, or null; each program run is added to RUNS
async function result(yaml, runs, timings) {
  const t0 = performance.now();
  const a = await assets;
  timings.load = a.loaded;
  // ran(PROGRAM): a new entry in RUNS for PROGRAM
  const ran = program => { const r = { program, log: [] }; runs.push(r); return r; };
  say('converting YAML');
  const tex = await sheetTeX(a, yaml, ran('charsheet').log);
  timings.lua = performance.now() - t0;
  if (!tex) return null;
  // texPDF(): the PDF that TeX makes from tex, or null
  const texPDF = async () => {
    const run = ran('tex');
    const pdf = await sheetPDF(a, tex, run.log);
    run.lackedFont = !pdf && missingFont.test(consoleText(run.log, true));
    return pdf;
  };
  say('typesetting');
  let pdf = await texPDF();
  if (runs.at(-1).lackedFont && !a.extras) {
    say('loading more fonts');
    a.extras = untarred(await fetched('extras.tar'));
    pdf = await texPDF();
  }
  timings.total = performance.now() - t0;
  return pdf;
}
