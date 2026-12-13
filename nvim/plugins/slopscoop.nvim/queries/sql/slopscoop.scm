; Symbols that deck anchors (path::name) can name. See queries/python/ for the
; captures. The comments right above a statement are part of it.
;
; The grammar (tree-sitter-sql) does not parse every dialect: SQLite's CREATE
; TRIGGER, for one, is an ERROR node, and so is what follows it in the file.
; Use line anchors there.

((comment)* @extent
  .
  (statement
    [
      (create_table
        (object_reference
          name: (identifier) @name))
      (create_view
        (object_reference
          name: (identifier) @name))
      (create_materialized_view
        (object_reference
          name: (identifier) @name))
      (create_function
        (object_reference
          name: (identifier) @name))
      (create_type
        (object_reference
          name: (identifier) @name))
      (create_sequence
        (object_reference
          name: (identifier) @name))
      (create_index
        column: (identifier) @name)
      (create_trigger
        (keyword_trigger)
        .
        (object_reference
          name: (identifier) @name))
    ]) @symbol)
