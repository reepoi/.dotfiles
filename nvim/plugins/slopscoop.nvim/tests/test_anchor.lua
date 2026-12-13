local H = dofile('tests/helpers.lua')
local MiniTest = require('mini.test')
local eq = MiniTest.expect.equality
local anchor = require('slopscoop.anchor')

local T = MiniTest.new_set()

T['parse and format round-trip'] = function()
  for _, spec in ipairs({ 'a/b.py', 'a/b.py:3', 'a/b.py:3-9', 'a/b.py::C.m', 'a/b.py::NAME' }) do
    eq(anchor.format(anchor.parse(spec)), spec)
  end
  eq(anchor.parse('a/b.py::C.m'), { path = 'a/b.py', symbol = 'C.m' })
  eq(anchor.parse('a/b.py:4-7'), { path = 'a/b.py', first = 4, last = 7 })
  eq(anchor.parse('a/b.clj::area.:circle'), { path = 'a/b.clj', symbol = 'area.:circle' })
  eq(anchor.parse('a/b.clj::helper-fn?'), { path = 'a/b.clj', symbol = 'helper-fn?' })
  eq(anchor.parse(''), nil)
end

local root
T['resolve'] = MiniTest.new_set({
  hooks = {
    pre_once = function()
      root = H.repo({
        ['pkg/mod.py'] = H.python,
        ['src/app.clj'] = H.clojure,
        ['src/Main.elm'] = H.elm,
        ['db/schema.sql'] = H.sql,
        ['web/app.mjs'] = H.javascript,
      })
    end,
  },
})

local function lines_of(spec)
  local range, err = anchor.resolve(root, anchor.parse(spec))
  return range and { range.first, range.last } or err
end

T['resolve']['functions, nested functions and classes'] = function()
  eq(lines_of('pkg/mod.py::top'), { 6, 9 })
  eq(lines_of('pkg/mod.py::top.inner'), { 7, 8 })
  eq(lines_of('pkg/mod.py::Pairs'), { 12, 24 })
  eq(lines_of('pkg/mod.py::Pairs.__init__'), { 15, 16 })
end

T['resolve']['module and class assignments'] = function()
  eq(lines_of('pkg/mod.py::SPLITS'), { 3, 3 })
  eq(lines_of('pkg/mod.py::Pairs.size'), { 13, 13 })
end

T['resolve']['line ranges and whole files'] = function()
  eq(lines_of('pkg/mod.py:3-5'), { 3, 5 })
  eq(lines_of('pkg/mod.py'), { 1, #H.python })
  eq(lines_of('pkg/mod.py:20-99'), 'pkg/mod.py has 24 lines, not 20-99')
end

T['resolve']['errors name the problem'] = function()
  eq(lines_of('pkg/mod.py::nothing'), 'no symbol nothing in pkg/mod.py')
  eq(lines_of('pkg/mod.py::inner'), 'no symbol inner in pkg/mod.py')
  eq(lines_of('pkg/mod.py::Pairs.value'), 'symbol Pairs.value is ambiguous in pkg/mod.py (lines 18, 22)')
  eq(lines_of('pkg/other.py::x'), 'no file pkg/other.py')
end

T['resolve']['decorators belong to the symbol'] = function()
  local symbols = anchor.symbols('python', H.python)
  local values = vim.tbl_filter(function(s)
    return s.name == 'Pairs.value'
  end, symbols)
  eq(vim.tbl_map(function(s)
    return { s.first, s.last }
  end, values), { { 18, 20 }, { 22, 24 } })
end

T['resolve']['unsaved buffer edits count'] = function()
  local path = vim.fs.joinpath(root, 'pkg/mod.py')
  local buf = vim.fn.bufadd(path)
  vim.fn.bufload(buf)
  vim.api.nvim_buf_set_lines(buf, 0, 0, false, { '# added', '# added' })
  eq(lines_of('pkg/mod.py::top'), { 8, 11 })
  vim.api.nvim_buf_delete(buf, { force = true })
  eq(lines_of('pkg/mod.py::top'), { 6, 9 })
end

T['resolve']['clojure definitions, multimethods and protocols'] = function()
  eq(lines_of('src/app.clj::helper-fn?'), { 3, 4 })
  eq(lines_of('src/app.clj::area'), { 6, 6 })
  eq(lines_of('src/app.clj::area.:circle'), { 7, 7 })
  eq(lines_of('src/app.clj::area.:square'), { 8, 8 })
  eq(lines_of('src/app.clj::Shape.perimeter'), { 11, 11 })
  eq(lines_of('src/app.clj::Point'), { 13, 16 })
  eq(lines_of('src/app.clj::Point.perimeter'), { 15, 16 })
  eq(lines_of('src/app.clj::Circle.perimeter'), { 20, 21 })
  eq(lines_of('src/app.clj::Circle'), 'no symbol Circle in src/app.clj')
end

T['resolve']['elm definitions, types and case branches'] = function()
  eq(lines_of('src/Main.elm::Model'), { 3, 5 })
  eq(lines_of('src/Main.elm::Msg'), { 8, 10 })
  eq(lines_of('src/Main.elm::update'), { 13, 30 })
  eq(lines_of('src/Main.elm::update.Add'), { 17, 23 })
  eq(lines_of('src/Main.elm::update.Reset'), { 25, 30 })
  eq(lines_of('src/Main.elm::toBridge'), { 33, 33 })
  eq(lines_of('src/Main.elm::plain'), { 36, 37 })
  eq(lines_of('src/Main.elm::update.Add.Just'), 'no symbol update.Add.Just in src/Main.elm')
  eq(lines_of('src/Main.elm::zero'), 'no symbol zero in src/Main.elm')
end

T['resolve']['sql statements with their comments'] = function()
  eq(lines_of('db/schema.sql::schema'), { 1, 5 })
  eq(lines_of('db/schema.sql::schema_name'), { 6, 6 })
  eq(lines_of('db/schema.sql::lineage'), { 8, 10 })
end

T['resolve']['javascript functions, classes and module bindings'] = function()
  eq(lines_of('web/app.mjs::plain'), { 3, 6 })
  eq(lines_of('web/app.mjs::exported'), { 8, 8 })
  eq(lines_of('web/app.mjs::arrow'), { 10, 10 })
  eq(lines_of('web/app.mjs::box'), { 11, 11 })
  eq(lines_of('web/app.mjs::Shape'), { 13, 18 })
  eq(lines_of('web/app.mjs::Shape.area'), { 14, 16 })
  eq(lines_of('web/app.mjs::Shape.sides'), { 17, 17 })
end

-- The query contract, exercised with queries set for the test.
T['query'] = MiniTest.new_set({
  hooks = {
    post_case = function()
      vim.treesitter.query.set('python', 'slopscoop', nil)
    end,
  },
})

local function names(query, lines)
  vim.treesitter.query.set('python', 'slopscoop', query)
  return vim.tbl_map(function(s)
    return { s.name, s.first, s.last }
  end, anchor.symbols('python', lines))
end

T['query']['@extent widens the symbol'] = function()
  local query = '((comment)* @extent . (function_definition name: (identifier) @name) @symbol)'
  eq(names(query, { 'x = 1', '# one', '# two', 'def f():', '    pass' }), { { 'f', 2, 5 } })
end

T['query']['@qualifier and several @name nodes'] = function()
  local query = [[
    (class_definition
      name: (identifier) @qualifier
      body: (block (function_definition name: (identifier) @name . parameters: (parameters (identifier) @name)) @symbol))
  ]]
  eq(names(query, { 'class C:', '    def m(self):', '        pass' }), { { 'C.m.self', 2, 3 } })
end

T['query']['scopes qualify but are not symbols'] = function()
  local query = [[
    ((class_definition name: (identifier) @name) @symbol (#set! slopscoop.scope "true"))
    (function_definition name: (identifier) @name) @symbol
  ]]
  eq(names(query, { 'class C:', '    def m(self):', '        pass' }), { { 'C.m', 2, 3 } })
end

T['query']['#gsub! rewrites names'] = function()
  local query = '((function_definition name: (identifier) @name) @symbol (#gsub! @name "^test_" ""))'
  eq(names(query, { 'def test_load():', '    pass' }), { { 'load', 1, 2 } })
end

T['query']['tags.scm files work as they are'] = function()
  local tags = table.concat(vim.fn.readfile('deps/tree-sitter-python/queries/tags.scm'), '\n')
  eq(names(tags, { 'X = 1', 'class C:', '    def m(self):', '        f(X)' }), {
    { 'X', 1, 1 },
    { 'C', 2, 4 },
    { 'C.m', 3, 4 },
  })
end

T['query']['a broken query is an error, not a crash'] = function()
  vim.treesitter.query.set('python', 'slopscoop', '(nonsense) @symbol')
  local symbols, err = anchor.symbols('python', { 'x = 1' })
  eq(symbols, nil)
  eq(err:match('^the slopscoop query for python does not compile') ~= nil, true)
end

return T
