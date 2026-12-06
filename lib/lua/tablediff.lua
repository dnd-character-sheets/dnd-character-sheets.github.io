local M, __doc, thismodule = (require 'module52').new()

local table = require 'table'
local ipairs, pairs, type, tostring
    = ipairs, pairs, type, tostring

local stringf = string.format

__doc.__overview = [[
Diff and patch for tables.  

A delta is one of the following
  delete item at key d.delete
  insert d.insert at key d.at
  apply list of deltas d at d.map
  replace value at key d.replace with d.with

XXX TODO:
  - Option `reversible/replace` to deltas, to make reversible
    deltas with complete information
  - Implement and test a reverse function
]]

__doc.order = { 'deltas', 'apply', 'edit', 'viz' }

__doc.apply = [[function(delta list, table) returns table
Allocates and returns a new table that is the result
of applying the given deltas to the given table. Obeys
  apply(t1, deltas(t1, t2)) === t2
]]

local function edit(t, ds, materialize)
  for _, d in ipairs(ds) do
    if d.delete then
      t[d.delete] = nil
    elseif d.at then
      t[d.at] = d.insert
    elseif d.replace then
      t[d.replace] = d.with
    elseif d.map then
      if materialize then t[d.map] = t[d.map] or { } end
      edit(t[d.map], d, materialize)
    else
      assert(false)
    end
  end
end

function M.edit(t, ds)
  return edit(t, ds)
end

local function diagnose(t, ds, path)
  path = path or { }
  if type(t) ~= 'table' then
    require 'tabutil'
    if not path[1] then
      return stringf('Diagnosed a %s at the root?!', type(t))
    else
      return stringf('Bad delta path: %s', table.concat(table.map(tostring, path), '.'))
    end
  end
  for _, d in ipairs(ds) do
    if d.delete then
    elseif d.at then
    elseif d.replace then
    elseif d.map then
      table.insert(path, d.map)
      local fault = diagnose(t[d.map], d, path)
      if fault then return fault end
      table.remove(path)
    else
      assert(false)
    end
  end
end

M.diagnose = diagnose

__doc.add_to_empty = [[function(delta list) returns table
Uses the given deltas to initialize an empty table, filling
in missing values where needed.
]]

function M.add_to_empty(deltas)
  local t = { }
  edit(t, deltas, true)
  return t
end


function M.apply(ds, t)
  require 'tabutil'
  local u = table.deep_copy(t)
  edit(u, ds)
  return u
end

__doc.edit = [[function(table, delta list)
Mutate the given table by applying the given deltas.
We usually prefer `apply`.
]]

local function eprintf(...) io.stderr:write(string.format(...)) end

__doc.deltas = [[function(table1, table2, [replace]) returns delta list
List of changes need to transform table1 into table2.  Obeys
  apply(t1, deltas(t1, t2)) === t2
If replace is non-nil, include replace-form deltas.
]]

local function deltas(t1, t2, replace)
  local edits = { }
  for k, v1 in pairs(t1) do
    local v2 = t2[k]
    if type(v1) == 'table' and type(v2) == 'table' then
      local ds = deltas(v1, v2, replace)
      if ds[1] then
        ds.map = k
        table.insert(edits, ds)
      end
    elseif v1 ~= v2 then
      -- could just be { at = k, value = v2 } where v2 is possibly nil
      if v2 == nil then
        table.insert(edits, { delete = k })
      elseif replace then
        table.insert(edits, { replace = k, with = v2, was = v1 })
      else
        table.insert(edits, { delete = k })
        table.insert(edits, { at = k, insert = v2 })
      end
    end
  end
  for k, v2 in pairs(t2) do
    if t1[k] == nil then
      table.insert(edits, { at = k, insert = v2 })
    end
  end
  return edits
end  

M.deltas = deltas

__doc.viz = [=[function(delta list, [[tokeystring,] tostring]) returns string list
Visualize deltas.
]=]

function M.viz(ds, keyimage, image)
  if keyimage and not image then
    image = keyimage
  end
  keyimage = keyimage or tostring
  image = image or tostring
  local answers = { }
  local function q(v)
    if type(v) == 'string' then
      return stringf('%q', v)
    else
      return image(v)
    end
  end
  local function v(...) table.insert(answers, stringf(...)) end

  local function go(ds, prefix) 
    for _, d in ipairs(ds) do
      if d.delete then
        v('Remove entry at %s%s', prefix, keyimage(d.delete))
      elseif d.insert ~= nil then
        v('Insert %s at %s%s', q(d.insert), prefix, keyimage(d.at))
      elseif d.replace then
        v('At %s%s, replace %s with %s', prefix, keyimage(d.replace), q(d.was), q(d.with))
      elseif d.map then
        go(d, stringf('%s%s.', prefix, keyimage(d.map)))
      else
        require 'inspect'.show {bad_delta = d}
--        assert(false)
      end
    end
  end

  go(ds, '')
  return answers
end

do
  require 'tabutil'
  local eq = table.eq
  local old = {
    1, 2, 3, nest = { a = {9, 8}, b = { c = { } } }
  }
  local new = table.deep_copy(old)
  local add = {
    nest = { b = { c = { d = "e" } } }
  }
  assert(eq(deltas(old, new), {}))
  new.nest.b.c.d = "e"

  local delta1 = { map = 'nest', { map = 'b', { map = 'c', { at = 'd', insert = 'e' }}}}
  local rev1   = { map = 'nest', { map = 'b', { map = 'c', { delete = 'd' }}}}

  assert(eq(deltas(old, new), {delta1}), 'diff remove')
  assert(eq(deltas(new, old), {rev1}), "remove")

  assert(eq(M.apply(deltas(old, new), old), new), "patch forward")
  assert(eq(M.apply(deltas(new, old), new), old), "patch swap")

  -- N.B. replace functionality not tested here (did try it on haskell.org root.json)


end


return thismodule()
