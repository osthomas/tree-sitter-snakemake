; Python format field reference: plain variable unless a known job parameter
; (highlights.json `job_params`), in which case it is a label.
(format_field (name) @variable)

; job-parameter references -> label (config/input/log/output/params/resources/threads/wildcards)
((format_field (name) @label)
  (#match? @label "^(config|input|log|output|params|resources|threads|wildcards)"))

; Python conversion flag (!r / !s / !a)
(format_field (conversion) @function.builtin)

; Format spec (:q quote, :u unquoted, .2f, >10, ...)
(format_field (format_spec) @variable.parameter.builtin)

; Literal bash script text between format fields
(text) @string

; Escaped braces
(escaped_brace) @string.escape
