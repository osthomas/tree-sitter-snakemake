; inherits: python

; Snakemake has some magic on strings, which follows a specific grammar and gets exclusive injection:
;   - shell directive -> snakemake_shell (bash script + Python format fields),
;     for both a single string and concatenated strings
;   - other directives (input, output, params, etc) -> snakemake_iostr (wildcard definition):
;     for single strings only, either a positional parameter or a keyword-argument value
;     (direct children of directive_parameters; see the nested-string note below)
;
; iostr deliberately does NOT inject concatenated strings:
; the multi-line block form of input/output parses as a concatenated_string and a wildcard may span the boundary (e.g. 'aaa/{s' 'th}.else'),
; which cannot be highlighted when each fragment is injected separately.
; Shell keeps the concatenated injection because multi-line shell commands are the normal way to write them;
; a boundary-spanning field there simply renders imperfectly.
;
; iostr also does NOT inject strings nested inside expressions/functions,
; e.g. `input: expand("x_{sample}")`, `output: file_path.genomedb("{dbname}") / "pan..{site}.tsv"`,
; or `params: x = lambda _: str(foo("{a}"))`.  Only strings that sit as a *direct* child of the
; directive_parameters (a positional parameter or a keyword-argument value) get the wildcard
; sub-grammar; nested strings get a plain string highlight from the main grammar.
;
; Why the boundary: tree-sitter query child patterns match *direct children only*, so there is no
; structural way to say "a string anywhere under directive_parameters".  The alternative, the
; `#has-ancestor?` predicate, IS supported by nvim but is silently ignored by the tree-sitter CLI
; 0.26.8 (which only evaluates #match? / #not-match? / #any-of? / #eq?) — so the CLI test
; (`tree-sitter highlight --html`) would diverge from the editor, and the shell string (which also
; sits under directive_parameters) could not be excluded without #not-has-ancestor? (which nvim
; lacks).  Enumeration of every wrapper chain is impractical (75 distinct paths across the real
; Snakemake files we checked).  A scanner-emitted marker token (e.g. a SHELL_STRING_START flag)
; would restore full coverage with consumer-independent behaviour, but it only pays off for nested
; strings — which we accepted to leave unhighlighted — and it would re-introduce the very
; string-interior scanner state this injection design was chosen to avoid.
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
