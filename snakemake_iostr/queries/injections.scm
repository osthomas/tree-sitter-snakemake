; Inject the regex parser into wildcard constraint text for further highlighting.
; A constraint is a WILDCARD_REGEX clause, e.g. `\w+`, `[A-Z]+`, `a{3,5}`.
; Requires a regex grammar in the editor; if none is available the injection
; is silently skipped.
(wildcard
  (constraint) @injection.content
  (#set! injection.language "regex"))
