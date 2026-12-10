---Anchors name code by file and symbol or line range:
---
---  path                  the whole file
---  path:12               line 12
---  path:12-20            lines 12 to 20
---  path::Class.method    a symbol, found with the language's slopscoop query
local util = require('slopscoop.util')

local M = {}

---@class slopscoop.Anchor
---@field path string     relative to the git root
---@field symbol? string
---@field first? integer  1-based, inclusive
---@field last? integer

---@class slopscoop.Range
---@field path string     absolute
---@field first integer
---@field last integer

---@param spec string
---@return slopscoop.Anchor?
function M.parse(spec)
  local path, symbol = spec:match('^(.-)::(%S+)$')
  if path and path ~= '' then
    return { path = path, symbol = symbol }
  end
  local p, a, b = spec:match('^(.-):(%d+)%-(%d+)$')
  if p and p ~= '' then
    return { path = p, first = tonumber(a), last = tonumber(b) }
  end
  p, a = spec:match('^(.-):(%d+)$')
  if p and p ~= '' then
    return { path = p, first = tonumber(a), last = tonumber(a) }
  end
  if spec ~= '' and not spec:find('%s') then
    return { path = spec }
  end
  return nil
end

---@param anchor slopscoop.Anchor
---@return string
function M.format(anchor)
  if anchor.symbol then
    return anchor.path .. '::' .. anchor.symbol
  elseif anchor.first and anchor.first ~= anchor.last then
    return ('%s:%d-%d'):format(anchor.path, anchor.first, anchor.last)
  elseif anchor.first then
    return ('%s:%d'):format(anchor.path, anchor.first)
  end
  return anchor.path
end

---@class slopscoop.Symbol
---@field name string  dotted, qualified by enclosing symbols
---@field first integer
---@field last integer

-- Symbols by query and source text: decorating a deck resolves the same files
-- many times. Keyed weakly by the query, so `vim.treesitter.query.set` (or an
-- edited query file) starts afresh.
local cache = setmetatable({}, { __mode = 'k' })
local cached = 0

-- tags.scm files (the tree-sitter code navigation convention, accepted as
-- slopscoop queries) use directives Neovim does not define. They only matter
-- for docstrings, which slopscoop ignores.
for _, directive in ipairs({ 'strip!', 'select-adjacent!' }) do
  pcall(vim.treesitter.query.add_directive, directive, function() end, {})
end

---@param capture string
---@return 'symbol'|'name'|'extent'|'qualifier'|nil
local function role(capture)
  if capture == 'symbol' or vim.startswith(capture, 'definition.') then
    return 'symbol'
  elseif capture == 'name' or capture == 'extent' or capture == 'qualifier' then
    return capture
  end
end

---The rows that `node` covers, as adjusted by directives such as `#offset!`.
---@return integer first, integer last  0-based, inclusive
local function rows(node, source, metadata)
  local range = vim.treesitter.get_range(node, source, metadata)
  local first, last, end_col = range[1], range[4], range[5]
  if end_col == 0 and last > first then
    last = last - 1
  end
  return first, last
end

---The text of the nodes of one capture, as rewritten by directives such as
---`#gsub!`.
---@param nodes TSNode[]
---@return string[]
local function texts(nodes, source, metadata)
  -- Directives set one text per capture, so they apply only to a lone node.
  local opts = #nodes == 1 and { metadata = metadata } or nil
  return vim.tbl_map(function(node)
    return vim.treesitter.get_node_text(node, source, opts)
  end, nodes)
end

---The symbols that the language's `slopscoop` query captures in `lines`.
---
---A match names one symbol: `@symbol` (or a tags.scm `@definition.*`) is the
---node it covers, widened by any `@extent` nodes; its `@name` nodes, joined
---with dots, name it, after any `@qualifier` nodes. Enclosing symbols qualify
---its name. A match with `(#set! slopscoop.scope "true")` only qualifies the
---symbols inside it. When matches share a name node, the widest one stands.
---@param lang string
---@param lines string[]
---@return slopscoop.Symbol[]? symbols
---@return string? err
function M.symbols(lang, lines)
  if not pcall(vim.treesitter.language.add, lang) then
    return nil, ('no treesitter parser for %s (install one, e.g. :TSInstall %s)'):format(lang, lang)
  end
  local ok, query = pcall(vim.treesitter.query.get, lang, 'slopscoop')
  if not ok then
    return nil, ('the slopscoop query for %s does not compile: %s'):format(lang, query)
  elseif not query then
    return nil, ('no slopscoop query for %s (add queries/%s/slopscoop.scm)'):format(lang, lang)
  end
  local source = table.concat(lines, '\n')
  cache[query] = cache[query] or {}
  if cache[query][source] then
    return cache[query][source]
  end
  local tree = vim.treesitter.get_string_parser(source, lang):parse()[1]

  ---@class slopscoop.Definition
  ---@field node TSNode
  ---@field name string
  ---@field first integer
  ---@field last integer
  ---@field scope boolean

  local by_name = {} ---@type table<string, slopscoop.Definition> keyed by the first name node
  local order = {} ---@type string[]
  local by_node = {} ---@type table<string, slopscoop.Definition> every @symbol node, keyed by id
  for _, match, metadata in query:iter_matches(tree:root(), source, 0, -1) do
    local node, key, first, last
    local names, qualifiers = {}, {}
    for id, nodes in pairs(match) do
      local r = role(query.captures[id])
      if r == 'symbol' then
        node = nodes[#nodes]
      end
      if r == 'symbol' or r == 'extent' then
        for _, n in ipairs(nodes) do
          local a, b = rows(n, source, metadata[id])
          first, last = math.min(first or a, a), math.max(last or b, b)
        end
      elseif r == 'name' then
        key = nodes[1]:id()
        vim.list_extend(names, texts(nodes, source, metadata[id]))
      elseif r == 'qualifier' then
        vim.list_extend(qualifiers, texts(nodes, source, metadata[id]))
      end
    end
    if node and #names > 0 then
      local def = {
        node = node,
        name = table.concat(vim.list_extend(qualifiers, names), '.'),
        first = first,
        last = last,
        scope = metadata['slopscoop.scope'] == 'true',
      }
      local seen = by_name[key]
      if not seen then
        by_name[key], order[#order + 1] = def, key
      elseif def.last - def.first > seen.last - seen.first then
        -- Update in place: nodes already recorded must keep naming one entry.
        for k, v in pairs(def) do
          seen[k] = v
        end
      end
      by_node[node:id()] = by_name[key]
    end
  end

  table.sort(order, function(a, b)
    local x, y = by_name[a], by_name[b]
    return x.first < y.first or (x.first == y.first and x.last > y.last)
  end)
  local symbols = {}
  for _, key in ipairs(order) do
    local def = by_name[key]
    if not def.scope then
      local parts = { def.name }
      local parent, last = def.node:parent(), def
      while parent do
        local outer = by_node[parent:id()]
        -- A symbol and its wrapper (a decorated definition) qualify it once.
        if outer and outer ~= last then
          table.insert(parts, 1, outer.name)
          last = outer
        end
        parent = parent:parent()
      end
      symbols[#symbols + 1] = { name = table.concat(parts, '.'), first = def.first + 1, last = def.last + 1 }
    end
  end
  if cached >= 64 then
    cache, cached = setmetatable({}, { __mode = 'k' }), 0
    cache[query] = {}
  end
  cache[query][source], cached = symbols, cached + 1
  return symbols
end

---@param path string
---@param lines string[]
---@return string?
local function language(path, lines)
  local ft = vim.filetype.match({ filename = path, contents = lines })
  return ft and vim.treesitter.language.get_lang(ft) or nil
end

---Resolve `anchor` to lines of a file in `root`.
---@param root string
---@param anchor slopscoop.Anchor
---@return slopscoop.Range? range
---@return string? err
function M.resolve(root, anchor)
  local path = vim.fs.joinpath(root, anchor.path)
  local lines = util.lines(path)
  if not lines then
    return nil, 'no file ' .. anchor.path
  end
  if not anchor.symbol then
    local first, last = anchor.first or 1, anchor.last or #lines
    if first < 1 or last > #lines or first > last then
      return nil, ('%s has %d lines, not %d-%d'):format(anchor.path, #lines, first, last)
    end
    return { path = path, first = first, last = last }
  end
  local lang = language(path, lines)
  if not lang then
    return nil, 'unknown language for ' .. anchor.path
  end
  local symbols, err = M.symbols(lang, lines)
  if not symbols then
    return nil, err
  end
  local matches = vim.tbl_filter(function(symbol)
    return symbol.name == anchor.symbol
  end, symbols)
  if #matches == 0 then
    return nil, ('no symbol %s in %s'):format(anchor.symbol, anchor.path)
  elseif #matches > 1 then
    local at = vim.tbl_map(function(symbol)
      return tostring(symbol.first)
    end, matches)
    return nil, ('symbol %s is ambiguous in %s (lines %s)'):format(anchor.symbol, anchor.path, table.concat(at, ', '))
  end
  return { path = path, first = matches[1].first, last = matches[1].last }
end

---The text of a resolved range.
---@param range slopscoop.Range
---@return string[]
function M.text(range)
  local lines = util.lines(range.path) or {}
  return vim.list_slice(lines, range.first, range.last)
end

return M
