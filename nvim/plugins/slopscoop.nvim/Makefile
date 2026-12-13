.PHONY: test test-file deps clean

NVIM ?= nvim
CC ?= cc

# Parsers for the tests, at the revisions nvim-treesitter pins.
PARSERS = python clojure elm sql javascript
python_URL = https://github.com/tree-sitter/tree-sitter-python
python_REV = v0.25.0
clojure_URL = https://github.com/sogaiu/tree-sitter-clojure
clojure_REV = e43eff80d17cf34852dcd92ca5e6986d23a7040f
elm_URL = https://github.com/elm-tooling/tree-sitter-elm
elm_REV = 6d9511c28181db66daee4e883f811f6251220943
# The generated parser is on the gh-pages branch, which holds this revision.
sql_URL = https://github.com/derekstride/tree-sitter-sql
sql_REV = 851e9cb257ba7c66cc8c14214a31c44d2f1e954e
javascript_URL = https://github.com/tree-sitter/tree-sitter-javascript
javascript_REV = 58404d8cf191d69f2674a8fd507bd5776f46cb11

# Tests run with no user config and a scratch XDG tree.
TEST_HOME = $(CURDIR)/.tests
NVIM_TEST = XDG_DATA_HOME=$(TEST_HOME)/data XDG_STATE_HOME=$(TEST_HOME)/state \
	XDG_CACHE_HOME=$(TEST_HOME)/cache XDG_CONFIG_HOME=$(TEST_HOME)/config \
	$(NVIM) --headless --noplugin -u tests/minimal_init.lua

test: deps
	$(NVIM_TEST) -c "lua MiniTest.run()"

# make test-file FILE=tests/test_anchor.lua
test-file: deps
	$(NVIM_TEST) -c "lua MiniTest.run_file('$(FILE)')"

deps: deps/mini.test $(PARSERS:%=deps/parser/%.so)

deps/mini.test:
	git clone --depth 1 https://github.com/nvim-mini/mini.test $@

.PRECIOUS: deps/tree-sitter-%
deps/tree-sitter-%:
	git init -q $@
	git -C $@ fetch -q --depth 1 $($*_URL) $($*_REV)
	git -C $@ checkout -q FETCH_HEAD

deps/parser/%.so: deps/tree-sitter-%
	mkdir -p deps/parser
	$(CC) -O2 -shared -fPIC -I $</src $(wildcard $</src/*.c) -o $@

clean:
	rm -rf deps .tests
