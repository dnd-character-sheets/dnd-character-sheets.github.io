-- inline-yaml.lua: a pandoc filter that highlights YAML in inline code.
-- A span that holds a key and its value (KEY: value) is marked as YAML,
-- which pandoc highlights as it does YAML code blocks.  In HTML, a span
-- that is just a key is written as the highlighted key of such a pair;
-- pandoc's highlighter would color it as a value.  The keys are those
-- that charsheet-validation-keys lists, each also followed by SAVING and
-- by FONT, and those nested in them, as charsheet-keys-with-props lists
-- them; both scripts are in this filter's directory.  Case and
-- non-breaking spaces don't matter.

---@diagnostic disable: undefined-global

local here = pandoc.path.directory(PANDOC_SCRIPT_FILE)
local function listing(script)
  return pandoc.pipe(pandoc.path.join { here, script }, {}, '')
end

local keys = {}
for key in listing('charsheet-validation-keys'):gmatch '[^\n]+' do
  key = key:lower()
  keys[key], keys[key .. ' saving'], keys[key .. ' font'] = true, true, true
end
for nested in listing('charsheet-keys-with-props'):gmatch '\t([^\n]+)' do
  keys[nested:lower()] = true
end

function Code(code)
  local text = code.text:gsub('\u{a0}', ' ')
  if #code.classes > 0 then
    return nil
  elseif text:find ':%s' then
    code.classes:insert 'yaml'
    return code
  elseif keys[text:lower()] and FORMAT:match 'html' then
    local html = code.text:gsub('&', '&amp;'):gsub('<', '&lt;')
    return pandoc.RawInline('html', '<code class="sourceCode yaml"><span class="fu">' .. html .. '</span></code>')
  end
end
