[
  (manifest_item)
  (struct_item)
  (enum_item)
  (variant)
  (service_item)
  (layer_item)
  (trait_item)
  (impl_item)
  (brace_list)
  (parameters)
  (type_parameters)
  (type_arguments)
  (tuple_type)
  (block)
  (match_expr)
  (catch_expr)
  (try_expr)
  (provide_expr)
  (all_expr)
  (race_expr)
  (call_expr)
  (generic_call_expr)
  (member_expr)
  (construct_expr)
  (tuple_expr)
  (list_expr)
  (binary_expr)
] @indent.begin

; Clauses on their own line sit one level inside the function they belong to.
([
  (needs_clause)
  (fails_clause)
  (from_clause)
  (where_clause)
  (requires_clause)
  (ensures_clause)
] @indent.begin
  (#set! indent.immediate)
  (#set! indent.start_at_same_line))

[
  "}"
  ")"
  "]"
] @indent.branch

; An item's node starts at its first attribute, so the header below that
; attribute would otherwise be indented like the body.
(struct_item
  [
    (attribute)
    (pin)
  ]
  [
    (attribute)
    (pin)
    (visibility)
    "linear"
    "struct"
  ] @indent.branch)

(enum_item
  [
    (attribute)
    (pin)
  ]
  [
    (attribute)
    (pin)
    (visibility)
    "linear"
    "enum"
  ] @indent.branch)

(service_item
  [
    (attribute)
    (pin)
  ]
  [
    (attribute)
    (pin)
    (visibility)
    "shareable"
    "extern"
    "service"
  ] @indent.branch)

(trait_item
  [
    (attribute)
    (pin)
  ]
  [
    (attribute)
    (pin)
    (visibility)
    "trait"
  ] @indent.branch)

(impl_item
  [
    (attribute)
    (pin)
  ]
  [
    (attribute)
    (pin)
    (visibility)
    "impl"
  ] @indent.branch)

(variant
  [
    (attribute)
    (pin)
  ]
  [
    (attribute)
    (pin)
    (identifier)
    (raw_identifier)
  ] @indent.branch)

[
  (string)
  (raw_string)
  (block_string)
] @indent.auto
