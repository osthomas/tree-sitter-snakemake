; Wildcard interpolation name: highlight as variable
(wildcard (name) @variable)

; Format flag (:q etc.): highlight as builtin parameter
(wildcard (flag) @variable.parameter.builtin)

; Directive label references in wildcard interpolations
; e.g. {input}, {output.a}, {wildcards.sample}
((wildcard (name) @label)
  (#match? @label "^(input|jobid|log|output|params|resources|rule|threads|wildcards)"))

; Literal shell text between wildcards
(text) @string

; Escaped braces
(escaped_brace) @string.escape
