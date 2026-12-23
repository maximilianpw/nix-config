(fn_item) @function.outer

(fn_item
  body: (_) @function.inner)

(test_item) @function.outer

(test_item
  body: (_) @function.inner)

[
  (struct_item)
  (enum_item)
  (service_item)
  (layer_item)
  (trait_item)
  (impl_item)
] @class.outer

(parameter) @parameter.inner @parameter.outer

(closure_parameter) @parameter.inner @parameter.outer

(argument) @parameter.inner @parameter.outer
