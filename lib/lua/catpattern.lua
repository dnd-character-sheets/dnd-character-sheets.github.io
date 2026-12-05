local catpattern = { }

local __doc = { }
catpattern.__doc = __doc

__doc.run = [[function(f, { filename, ... })
If no filenames are present, run f(io.stdin, nil) for side effect.
Otherwise, for each filename, run f(fd, filename), where fd
is filename opened for read.  Every fd opened is closed.

Can reverse arguments without changing semantics.
]]

function catpattern.run(f, argv)
  if type(argv) == 'function' and type(f) == 'table' then
    argv, f = f, argv
  end
  if #argv == 0 then
    f(io.stdin, nil)
  else
    for _, filename in ipairs(argv) do
      local fd = assert(io.open(filename, 'r'))
      f(fd, filename)
      fd:close()
    end
  end
end

return catpattern
