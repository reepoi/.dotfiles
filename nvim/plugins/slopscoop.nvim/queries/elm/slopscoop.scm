; Symbols that deck anchors (path::name) can name. See queries/python/ for the
; captures. A definition's type annotation and doc comment ({-| ... -}) are part
; of it: when matches share a @name, the widest @symbol stands.

; update msg model = ..., with its annotation and doc comment if it has them
(file
  (value_declaration
    (function_declaration_left
      .
      (lower_case_identifier) @name)) @symbol)

(file
  (type_annotation
    name: (lower_case_identifier) @_annotated) @extent
  .
  (value_declaration
    (function_declaration_left
      .
      (lower_case_identifier) @name)) @symbol
  (#eq? @_annotated @name))

(file
  (block_comment) @_doc @extent
  .
  (type_annotation
    name: (lower_case_identifier) @_annotated) @extent
  .
  (value_declaration
    (function_declaration_left
      .
      (lower_case_identifier) @name)) @symbol
  (#lua-match? @_doc "^{%-|")
  (#eq? @_annotated @name))

(file
  (block_comment) @_doc @extent
  .
  (value_declaration
    (function_declaration_left
      .
      (lower_case_identifier) @name)) @symbol
  (#lua-match? @_doc "^{%-|"))

; type Msg = ..., type alias Model = ..., port toBridge : ...
(file
  [
    (type_declaration
      name: (upper_case_identifier) @name)
    (type_alias_declaration
      name: (upper_case_identifier) @name)
    (port_annotation
      name: (lower_case_identifier) @name)
  ] @symbol)

(file
  (block_comment) @_doc @extent
  .
  [
    (type_declaration
      name: (upper_case_identifier) @name)
    (type_alias_declaration
      name: (upper_case_identifier) @name)
    (port_annotation
      name: (lower_case_identifier) @name)
  ] @symbol
  (#lua-match? @_doc "^{%-|"))

; A branch of a case on a custom type, qualified by the definition it is in:
; update.SearchKey for `SearchKey key ->` in update, and the branch a nested
; case is in (sync.InWorkspace.Local). A qualified constructor is named without
; its module (T.JObject is JObject). Maybe and Result branches are left out.
((case_of_branch
  pattern: (pattern
    child: (union_pattern
      constructor: (upper_case_qid
        (upper_case_identifier) @name .)))) @symbol
  (#not-any-of? @name "Just" "Nothing" "Ok" "Err"))
