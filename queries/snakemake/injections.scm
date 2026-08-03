; inherits: python

; Inject snakemake_iostr into all plain string content.
; F-string interpolations are already (interpolation) nodes handled by Python,
; so string_content only contains literal text — {x} patterns are Snakemake wildcards.
((string (string_content) @injection.content)
 (#set! injection.language "snakemake_iostr"))

; Route *pure string* shell commands to the snakemake_shell sub-grammar
; (phase 1: wildcard interpolation; phase 2: bash).  "Pure" means the shell
; argument is a single string literal or adjacent concatenated strings, not a
; dynamic Python expression — the two patterns below only match strings that
; are direct children of directive_parameters.  They come last so that the
; iostr fallback above is overridden for the same content range (last-wins).
; Strings inside dynamic expressions (e.g. `shell: "cmd" + suffix`) are nested
; under binary_operator/conditional_expression/etc. and therefore fall back to
; iostr above.
((directive name: "shell"
  (directive_parameters (string (string_content) @injection.content)))
 (#set! injection.language "snakemake_shell"))

((directive name: "shell"
  (directive_parameters (concatenated_string (string (string_content) @injection.content))))
 (#set! injection.language "snakemake_shell"))
