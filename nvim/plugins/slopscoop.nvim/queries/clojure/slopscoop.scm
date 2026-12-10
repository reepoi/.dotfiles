; Symbols that deck anchors (path::name) can name. See queries/python/ for the
; captures. Metadata (^:private) is not part of a sym_lit's name.

; (defn helper-fn? ...), (def x ...), (defrecord Point ...)
((list_lit
  .
  (sym_lit
    name: (sym_name) @_def)
  .
  (sym_lit
    name: (sym_name) @name)) @symbol
  (#any-of? @_def
    "def" "defonce" "defn" "defn-" "defmacro" "defmulti" "defprotocol" "defrecord" "deftype"
    "definterface" "defstruct" "deftest"))

; (defmethod area :circle ...) is area.:circle; the defmulti is area.
((list_lit
  .
  (sym_lit
    name: (sym_name) @_def)
  .
  (sym_lit
    name: (sym_name) @name)
  .
  [
    (kwd_lit)
    (sym_lit)
  ] @name) @symbol
  (#eq? @_def "defmethod"))

; (extend-type Point Shape (area [this] ...)) qualifies area as Point.area.
((list_lit
  .
  (sym_lit
    name: (sym_name) @_def)
  .
  (sym_lit
    name: (sym_name) @name)) @symbol
  (#eq? @_def "extend-type")
  (#set! slopscoop.scope "true"))

; Protocol methods: signatures in defprotocol, implementations in defrecord,
; deftype and extend-type, e.g. Point.area.
((list_lit
  .
  (sym_lit
    name: (sym_name) @_def)
  (list_lit
    .
    (sym_lit
      name: (sym_name) @name)
    .
    [
      (vec_lit)
      (list_lit)
    ]) @symbol)
  (#any-of? @_def "defprotocol" "defrecord" "deftype" "extend-type"))
