; Wildcard name: highlight as variable (parts get refined below)
(wildcard (name) @variable)

; Attribute access: object.attr
(wildcard
  (name
    (attribute
      "." @punctuation.delimiter
      attribute: (identifier) @variable.member)))

; Literal string text between wildcard expressions
(text) @string

; Constraint content: inject as regex for further highlighting
(wildcard
  (constraint) @injection.content
  (#set! injection.language "regex"))

; Escaped braces
(escaped_brace) @string.escape
