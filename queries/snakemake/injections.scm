; inherits: python

; Snakemake has some magic on strings, which follows a specific grammar and gets exclusive injection:
;   - shell directive -> snakemake_shell (bash script + Python format fields),
;     for both a single string and concatenated strings
;   - other directives (input, output, params, etc) -> snakemake_iostr (wildcard definition):
;     for single strings only, either a positional parameter or a keyword-argument value
;
; iostr deliberately does NOT inject concatenated strings:
; the multi-line block form of input/output parses as a concatenated_string and a wildcard may span the boundary (e.g. 'aaa/{s' 'th}.else'),
; which cannot be highlighted when each fragment is injected separately.
; Shell keeps the concatenated injection because multi-line shell commands are the normal way to write them;
; a boundary-spanning field there simply renders imperfectly.
;
; Everything else (docstrings, strings nested inside expressions/functions, e.g. `input: expand("x_{sample}")`, `shell: "cmd" + suffix`)
; is NOT injected and gets a plain string highlight from the main grammar.
; The directive `name` field is an anonymous token, so the shell exclusion in the iostr rules matches the directive node's text instead.

; ---- shell -> snakemake_shell (single + concatenated) ----
((directive name: "shell"
  (directive_parameters (string (string_content) @injection.content)))
 (#set! injection.language "snakemake_shell"))

((directive name: "shell"
  (directive_parameters (concatenated_string (string (string_content) @injection.content))))
 (#set! injection.language "snakemake_shell"))

; ---- other directives -> snakemake_iostr (exclude shell, single strings only) ----
; positional single string: "{sample}.txt"
((directive
  (directive_parameters (string (string_content) @injection.content)))
 @_directive
 (#not-match? @_directive "^shell:.*")
 (#set! injection.language "snakemake_iostr"))

; keyword-argument single string: a = "{sample}.txt"
((directive
  (directive_parameters
    (keyword_argument (string (string_content) @injection.content))))
 @_directive
 (#not-match? @_directive "^shell:.*")
 (#set! injection.language "snakemake_iostr"))
