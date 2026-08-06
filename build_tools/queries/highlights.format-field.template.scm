; ---- Python format fields (shared by snakemake_message and snakemake_shell) ----

; Format field reference: plain variable unless a known job parameter
; (highlights.json `job_params`), in which case it is a label.
(format_field (name) @variable)

; Attribute access: object.attr
(format_field
  (name
    (attribute
      "." @punctuation.delimiter
      attribute: (identifier) @variable.member)))

; Subscript access: value[index]
(format_field
  (name
    (subscript
      "[" @punctuation.bracket
      (index) @number
      "]" @punctuation.bracket)))

; Python conversion flag (!r / !s / !a)
(format_field (conversion) @function.builtin)

; Format spec (:q quote, :u unquoted, .2f, >10, ...)
(format_field (format_spec) @variable.parameter.builtin)

; Escaped braces {{ / }} (literal { / } for bash)
(escaped_brace) @string.escape
