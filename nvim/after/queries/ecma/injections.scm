;; extends

; Cypher (Neo4j) queries in JS/TS strings. Parser registered in lua/plugins/treesitter.lua.
; Note: #match? patterns are very magic (\v) in Neovim, and \_s does not match the
; newlines in node text, hence \_[^A-Za-z] to skip leading whitespace.

; Template strings that start with a Cypher clause
((template_string) @injection.content
  (#match? @injection.content "^`\\_[^A-Za-z]{-}(OPTIONAL\\_[^A-Za-z]+MATCH|MATCH|MERGE|UNWIND|CALL)>")
  (#offset! @injection.content 0 1 0 -1)
  (#set! injection.include-children)
  (#set! injection.language "cypher"))

; Plain "..." / '...' strings that start with a Cypher clause
((string
  (string_fragment) @injection.content)
  (#match? @injection.content "^\\s*(OPTIONAL\\s+MATCH|MATCH|MERGE|UNWIND|CALL)>")
  (#set! injection.language "cypher"))

; Explicit tag: /* cypher */ `...`
((comment) @_tag
  .
  (template_string) @injection.content
  (#eq? @_tag "/* cypher */")
  (#offset! @injection.content 0 1 0 -1)
  (#set! injection.include-children)
  (#set! injection.language "cypher"))
