; Symbols that deck anchors (path::name) can name. See queries/python/ for the
; captures. `export` and a doc comment (/** ... */) belong to the definition:
; when matches share a @name, the widest @symbol stands.

; function f() {}, function* g() {}, class C {}, and methods and fields: C.m
(function_declaration
  name: (identifier) @name) @symbol

(generator_function_declaration
  name: (identifier) @name) @symbol

(class_declaration
  name: (identifier) @name) @symbol

(method_definition
  name: (property_identifier) @name) @symbol

(field_definition
  property: (property_identifier) @name) @symbol

; Module-level const, let and var, e.g. const area = (s) => ...
(program
  [
    (lexical_declaration
      (variable_declarator
        name: (identifier) @name))
    (variable_declaration
      (variable_declarator
        name: (identifier) @name))
  ] @symbol)

(export_statement
  declaration: [
    (function_declaration
      name: (identifier) @name)
    (generator_function_declaration
      name: (identifier) @name)
    (class_declaration
      name: (identifier) @name)
    (lexical_declaration
      (variable_declarator
        name: (identifier) @name))
    (variable_declaration
      (variable_declarator
        name: (identifier) @name))
  ]) @symbol

((comment) @_doc @extent
  .
  [
    (function_declaration
      name: (identifier) @name)
    (generator_function_declaration
      name: (identifier) @name)
    (class_declaration
      name: (identifier) @name)
    (method_definition
      name: (property_identifier) @name)
    (field_definition
      property: (property_identifier) @name)
    (lexical_declaration
      (variable_declarator
        name: (identifier) @name))
    (variable_declaration
      (variable_declarator
        name: (identifier) @name))
    (export_statement
      declaration: [
        (function_declaration
          name: (identifier) @name)
        (generator_function_declaration
          name: (identifier) @name)
        (class_declaration
          name: (identifier) @name)
        (lexical_declaration
          (variable_declarator
            name: (identifier) @name))
        (variable_declaration
          (variable_declarator
            name: (identifier) @name))
      ])
  ] @symbol
  (#lua-match? @_doc "^/%*%*"))
