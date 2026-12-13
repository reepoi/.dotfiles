local H = {}

---Write `files` (path -> lines) into a new git repository with one commit.
---@param files table<string, string[]>
---@return string root
function H.repo(files)
  local root = vim.fs.normalize(vim.fn.tempname())
  vim.fn.mkdir(root, 'p')
  root = vim.uv.fs_realpath(root)
  for path, lines in pairs(files) do
    H.write(root, path, lines)
  end
  local function git(args)
    local result = vim.system(vim.list_extend({ 'git', '-C', root, '-c', 'user.name=t', '-c', 'user.email=t@t' }, args)):wait()
    assert(result.code == 0, result.stderr)
  end
  git({ 'init', '-q' })
  git({ 'add', '-A' })
  git({ 'commit', '-q', '-m', 'init', '--allow-empty' })
  return root
end

---@param root string
---@param path string
---@param lines string[]
function H.write(root, path, lines)
  local full = vim.fs.joinpath(root, path)
  vim.fn.mkdir(vim.fs.dirname(full), 'p')
  vim.fn.writefile(lines, full)
end

H.python = {
  'import os',
  '',
  'SPLITS = ("train", "val")',
  '',
  '',
  'def top(x):',
  '    def inner():',
  '        return x',
  '    return inner',
  '',
  '',
  'class Pairs:',
  '    size = 3',
  '',
  '    def __init__(self):',
  '        self.a = 1',
  '',
  '    @property',
  '    def value(self):',
  '        return self.a',
  '',
  '    @value.setter',
  '    def value(self, v):',
  '        self.a = v',
}

H.clojure = {
  '(ns my.app)',
  '',
  '(defn ^:private helper-fn? [x]',
  '  x)',
  '',
  '(defmulti area :shape)',
  '(defmethod area :circle [c] 1)',
  '(defmethod area :square [s] 2)',
  '',
  '(defprotocol Shape',
  '  (perimeter [this]))',
  '',
  '(defrecord Point [x y]',
  '  Shape',
  '  (perimeter [this]',
  '    0))',
  '',
  '(extend-type Circle',
  '  Shape',
  '  (perimeter',
  '    ([this] 1)))',
}

H.elm = {
  'module Main exposing (main)',
  '',
  '{-| The app state. -}',
  'type alias Model =',
  '    { count : Int }',
  '',
  '',
  'type Msg',
  '    = Add Int',
  '    | Reset',
  '',
  '',
  '{-| Doc for update -}',
  'update : Msg -> Model -> Model',
  'update msg model =',
  '    case msg of',
  '        Add n ->',
  '            case Just n of',
  '                Just _ ->',
  '                    model',
  '',
  '                Nothing ->',
  '                    model',
  '',
  '        Reset ->',
  '            let',
  '                zero =',
  '                    0',
  '            in',
  '            { model | count = zero }',
  '',
  '',
  'port toBridge : Int -> Cmd msg',
  '',
  '',
  'plain =',
  '    1',
}

H.sql = {
  '-- One row per schema',
  'CREATE TABLE schema (',
  '  id INTEGER PRIMARY KEY,',
  '  name TEXT',
  ');',
  'CREATE INDEX schema_name ON schema(name);',
  '',
  '-- Every ancestor',
  '-- of each schema',
  'CREATE VIEW lineage AS SELECT id FROM schema;',
}

H.javascript = {
  'import fs from "node:fs";',
  '',
  '/** Doc */',
  'function plain(a) {',
  '  return a;',
  '}',
  '',
  'export function exported() {}',
  '',
  'const arrow = (x) => x + 1;',
  'export const box = { a: 1 };',
  '',
  'class Shape {',
  '  area() {',
  '    return 1;',
  '  }',
  '  sides = 2;',
  '}',
}

H.deck = {
  '# Data',
  '',
  'Intro prose for the topic.',
  '',
  '## Top-level function',
  '',
  'Why top exists.',
  '@code pkg/mod.py::top',
  '',
  '```python',
  '## not a heading',
  '@code not/an.py::anchor',
  '```',
  '',
  '## The class {#pairs}',
  '@code pkg/mod.py::Pairs.__init__',
  'Between anchors.',
  '@code pkg/mod.py:3',
  '',
  '# Tests',
  '',
  '## Broken anchor',
  '@code pkg/mod.py::missing',
}

---Close every window and wipe every buffer.
function H.reset()
  vim.cmd('silent! %bwipeout!')
  vim.cmd('silent! only')
end

return H
