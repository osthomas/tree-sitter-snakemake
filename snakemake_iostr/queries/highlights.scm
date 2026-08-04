; Wildcard name: highlight as variable (parts get refined below)
(wildcard (name) @variable)

; Attribute access: object.attr
(wildcard
  (name
    (attribute
      "." @punctuation.delimiter
      attribute: (identifier) @variable.member)))

; Subscript access: value[index]
(wildcard
  (name
    (subscript
      "[" @punctuation.bracket
      (index) @number
      "]" @punctuation.bracket)))

; Format flag (:q etc.): highlight as builtin parameter
(wildcard (flag) @variable.parameter.builtin)

; Literal string text between wildcard expressions
(text) @string

; Constraint content: inject as regex for further highlighting
(wildcard
  (constraint) @injection.content
  (#set! injection.language "regex"))

; Escaped braces
(escaped_brace) @string.escape
