; Wildcard name: highlight as variable
(wildcard (name) @variable)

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
