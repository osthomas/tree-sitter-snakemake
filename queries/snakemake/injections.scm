; inherits: python

; Snakemake has some magic on strings, which follows a specific grammar and gets exclusive injection.
; Routing is by explicit whitelist of directive names (the directive `name` field is an anonymous
; token, so the rules below match the directive node's text directly):
;   - shell -> snakemake_shell (bash embedded + Python format-field interpolation):
;     for both a single string and concatenated strings
;   - message/script/notebook -> snakemake_message (Python format-field interpolation only,
;     no bash): message:/script:/notebook: strings are prose / file paths, not shell commands.
;   - wildcard-definition directives (input, output, log, params, ...) -> snakemake_iostr
;     (wildcard definition): for single strings only, either a positional parameter or a
;     keyword-argument value (direct children of directive_parameters; see the nested-string note below)
;
; The split follows how Snakemake actually treats the strings:
;   - shell: is expanded with `format_wildcards` (jobs.py) using Python's string.Formatter
;     and executed as a bash script, so snakemake_shell embeds the bash grammar and models
;     the format fields (name/attribute/subscript + conversion + format_spec) on top.
;   - message: is also expanded with `format_wildcards`, but it is prose, not a shell command:
;     snakemake_message models only the format fields.  script:/notebook: paths are expanded
;     with `utils.format(path, wildcards=..., params=...)` (jobs.py `_path_to_source_file`,
;     notebook.py) — the same string.Formatter semantics, restricted to wildcards/params —
;     so they share snakemake_message (single strings only, since these are file paths).
;   - input/output/log/benchmark/params/conda/container/singularity/containerized are expanded
;     with `apply_wildcards` (WILDCARD_REGEX), where the wildcard name is validated as a plain
;     Python identifier (letters/digits/underscores).  Dotted names like {params.x} fail with
;     "bad character in group name", subscripted names like {sample[i]} never match, and
;     {name:q} flags are not part of the pattern — so snakemake_iostr models only an identifier
;     plus an optional {name,constraint} regex.
;   - wrapper:/cwl:/template_engine: values are tags/paths, not format strings: no injection.
;   - envmodules: are plain module names (e.g. "bio/bwa/0.7.9"), no wildcards/format: no injection.
;
; iostr deliberately does NOT inject concatenated strings:
; the multi-line block form of input/output parses as a concatenated_string and a wildcard may span the boundary (e.g. 'aaa/{s' 'th}.else'),
; which cannot be highlighted when each fragment is injected separately.
; Shell/message keep the concatenated injection because multi-line shell commands are the normal way to write them;
; a boundary-spanning field there simply renders imperfectly.
;
; iostr also does NOT inject strings nested inside expressions/functions in general —
; e.g. `input: expand("x_{sample}")`, `output: file_path.genomedb("{dbname}") / "pan..{site}.tsv"`,
; or `params: x = lambda _: str(foo("{a}"))`.  Only strings that sit as a *direct* child of the
; directive_parameters (a positional parameter or a keyword-argument value), or as the first
; positional argument of a whitelisted magic function (see "function calls" below), get the
; sub-grammar; other nested strings get a plain string highlight from the main grammar.
;
; Why the boundary: the magic on a string is decided at runtime, not by its static syntax.
; Whether `{...}` inside a nested string acts as a wildcard/format field depends on the enclosing
; runtime function — `expand("x_{sample}")`, `file_path.genomedb("{dbname}")`, a lambda body, ...
; — which a parser cannot know.  Only strings whose context is defined by Snakemake's own grammar
; (a directive argument) or by a whitelisted function whose string semantics are fixed by its
; implementation have statically knowable semantics.  This is therefore a consequence of runtime
; inference, independent of how the strings are parsed (injection vs. scanner marker tokens would
; both be unable to decide the nested cases).

; ---- shell -> snakemake_shell (bash + Python format-field interpolation) ----
; shell: is expanded with `format_wildcards` (jobs.py) using Python's
; string.Formatter and executed as a bash script; snakemake_shell embeds the
; bash grammar with format fields recognized on top.
((directive
  name: "shell"
  (directive_parameters (string (string_content) @injection.content)))
 (#set! injection.language "snakemake_shell"))

((directive
  name: "shell"
  (directive_parameters (concatenated_string (string (string_content) @injection.content))))
 (#set! injection.language "snakemake_shell"))

; ---- `shell(...)` call -> snakemake_shell ----
; In rule bodies (run: blocks) `shell("cmd")` executes the command via
; `snakemake.shell` (shell.py), which expands the string with
; `format(cmd, ...)` — the same string.Formatter semantics as the shell:
; directive (format_wildcards).  The first positional argument is the command.
((call
  function: (identifier) @_func
  arguments: (argument_list
    .
    (string (string_content) @injection.content)))
 (#eq? @_func "shell")
 (#set! injection.language "snakemake_shell"))

; ---- message/script/notebook -> snakemake_message (format fields only) ----
; message: is prose expanded with `format_wildcards`; script:/notebook: paths
; are expanded with `utils.format(path, wildcards=..., params=...)`.  None of
; them is a shell command, so they get the format-field grammar without bash.
((directive
  name: ["message" "script" "notebook"]
  (directive_parameters (string (string_content) @injection.content)))
 (#set! injection.language "snakemake_message"))

((directive
  name: "message"
  (directive_parameters (concatenated_string (string (string_content) @injection.content))))
 (#set! injection.language "snakemake_message"))

; ---- wildcard-definition directives -> snakemake_iostr (single strings only) ----
; input/output/log/benchmark/params/conda/container/singularity/containerized are expanded
; with `apply_wildcards` (WILDCARD_REGEX), where the wildcard name is validated as a plain
; Python identifier (letters/digits/underscores); dotted or subscripted names like
; {params.x} / {sample[i]} are rejected at runtime, so the sub-grammar only models
; identifier + optional {name,constraint}.
((directive
  name: [
    "benchmark"
    "conda"
    "container"
    "containerized"
    "input"
    "log"
    "output"
    "params"
    "singularity"
  ]
  (directive_parameters (string (string_content) @injection.content)))
 (#set! injection.language "snakemake_iostr"))

; keyword-argument single string: a = "{sample}.txt"
((directive
  name: [
    "benchmark"
    "conda"
    "container"
    "containerized"
    "input"
    "log"
    "output"
    "params"
    "singularity"
  ]
  (directive_parameters
    (keyword_argument (string (string_content) @injection.content))))
 (#set! injection.language "snakemake_iostr"))

; ---- magic function calls -> snakemake_iostr ----
; The first positional string argument of these functions is a path/pattern that
; is expanded with apply_wildcards / WILDCARD_REGEX (io/__init__.py):
;   glob_wildcards(pattern)              — explicitly a wildcard pattern
;   ancient/directory/flag/local/protected/temp/temporary/touch(value) — path flags
; The `.` anchor restricts the match to the first string of the argument list.
; NOTE: expand() is intentionally NOT included: its pattern is expanded with
; string.Formatter plus a wildcard subset (the extraction regex excludes `.`/`!`/`:`),
; mixing wildcard definitions with format fields — neither sub-grammar fits alone.
((call
  function: (identifier) @_func
  arguments: (argument_list
    .
    (string (string_content) @injection.content)))
 (#any-of? @_func "ancient" "directory" "flag" "glob_wildcards" "local" "protected" "temp" "temporary" "touch")
 (#set! injection.language "snakemake_iostr"))
