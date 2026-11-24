// headless.cjs -- drive a headless browser from Node, with nothing to install
//
// started(COMMAND): runs browser COMMAND (Chrome or Chromium, driven by the
// Chrome DevTools Protocol, or Firefox, driven by WebDriver BiDi) with a
// throwaway profile, and returns { open(url), evaluate(expr) -> value,
// reload(), close() }.  served(DIR): the URL of DIR as a web server on this
// machine serves it.  Node 22 has WebSocket; Node 20 needs
// --experimental-websocket.
'use strict';
const { spawn } = require('child_process');
const fs = require('fs');
const http = require('http');
const os = require('os');
const path = require('path');

// a JSON-RPC connection over a WebSocket: send(method, params, extra) -> result
function rpc(wsurl) {
  const ws = new WebSocket(wsurl);
  let id = 0;
  const pending = new Map();
  ws.onmessage = ({ data }) => {
    const m = JSON.parse(data);
    if (!pending.has(m.id)) return;
    const { resolve, reject } = pending.get(m.id);
    pending.delete(m.id);
    m.error ? reject(new Error(JSON.stringify(m.error))) : resolve(m.result);
  };
  const send = (method, params = {}, extra = {}) => new Promise((resolve, reject) => {
    pending.set(++id, { resolve, reject });
    ws.send(JSON.stringify({ id, method, params, ...extra }));
  });
  return new Promise((resolve, reject) => { ws.onopen = () => resolve(send); ws.onerror = reject; });
}

// the WebSocket URL a browser announces on stderr, matched by PATTERN
function announced(child, pattern) {
  return new Promise((resolve, reject) => {
    let text = '';
    child.stderr.on('data', d => { text += d; const m = text.match(pattern); if (m) resolve(m[1]); });
    child.on('exit', code => reject(new Error(`browser exited (${code}): ${text}`)));
  });
}

// stop CHILD, which leads a process group, and every helper process it
// started, then remove PROFILE, warning if it cannot; resolves when done
function stopped(child, profile) {
  return new Promise(resolve => {
    child.on('exit', () => {
      try {
        fs.rmSync(profile, { recursive: true, force: true, maxRetries: 20, retryDelay: 100 });
      } catch (e) {
        console.error(`headless: could not remove ${profile}: ${e.message}`);
      }
      resolve();
    });
    process.kill(-child.pid, 'SIGTERM');
  });
}

// run browser COMMAND with ARGS, leading a process group of its own
const browserProcess = (command, args) => spawn(command, args, { detached: true });

// For each protocol: start COMMAND with PROFILE, and return its driver.
const drivers = {
  async devtools(command, profile) {
    const child = browserProcess(command, ['--headless=new', `--user-data-dir=${profile}`, '--no-first-run',
      '--no-default-browser-check', '--remote-debugging-port=0', 'about:blank']);
    const send = await rpc(await announced(child, /DevTools listening on (ws:\S+)/));
    let session;
    const page = (method, params) => send(method, params, { sessionId: session });
    return {
      async open(u) {
        const { targetId } = await send('Target.createTarget', { url: u });
        ({ sessionId: session } = await send('Target.attachToTarget', { targetId, flatten: true }));
      },
      async evaluate(expression) {
        const r = await page('Runtime.evaluate', { expression, awaitPromise: true, returnByValue: true });
        if (r.exceptionDetails) throw new Error(JSON.stringify(r.exceptionDetails));
        return r.result.value;
      },
      reload: () => page('Page.reload', {}),
      close: () => stopped(child, profile),
    };
  },
  async bidi(command, profile) {
    const child = browserProcess(command, ['--headless', '--profile', profile, '--remote-debugging-port', '0', '--no-remote']);
    const send = await rpc((await announced(child, /WebDriver BiDi listening on (ws:\S+)/)) + '/session');
    await send('session.new', { capabilities: {} });
    const { contexts: [{ context }] } = await send('browsingContext.getTree', {});
    return {
      open: u => send('browsingContext.navigate', { context, url: u, wait: 'complete' }),
      async evaluate(expression) {
        const r = await send('script.evaluate', { expression, target: { context }, awaitPromise: true });
        if (r.type === 'exception') throw new Error(JSON.stringify(r.exceptionDetails));
        return r.result.value;
      },
      reload: () => send('browsingContext.reload', { context, wait: 'complete' }),
      close: () => stopped(child, profile),
    };
  },
};

function started(command) {
  const profile = fs.mkdtempSync(path.join(os.tmpdir(), 'headless-'));
  return drivers[/firefox/.test(path.basename(command)) ? 'bidi' : 'devtools'](command, profile);
}

function served(dir) {
  const types = { '.html': 'text/html', '.css': 'text/css', '.js': 'text/javascript', '.json': 'application/json' };
  const server = http.createServer((request, response) => {
    const file = path.join(dir, decodeURIComponent(new URL(request.url, 'http://localhost').pathname));
    fs.readFile(file, (error, data) => {
      response.writeHead(error ? 404 : 200, { 'Content-Type': types[path.extname(file)] || 'application/octet-stream' });
      response.end(error ? '' : data);
    });
  });
  return new Promise(resolve => server.listen(0, '127.0.0.1', () => {
    server.unref();
    resolve(`http://127.0.0.1:${server.address().port}/`);
  }));
}

module.exports = { started, served };
