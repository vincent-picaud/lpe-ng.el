# lpe-ng.el Project Context

## Overview
**lpe-ng.el** (next generation) is a rewrite of **lpe.el** using literate programming.
Goal: clean up and transfer the functionalities of `lpe.el` (see `lpe.org`) to `lpe-ng.el` (see `lpe-ng.org`).

## Workflow
- **Literate programming only**: all code is written in `*.org` files and tangled afterwards. The generated `.el` files are never edited by hand; regenerate them by tangling (`make`).
- **Files**:
  - Main source: `lpe-ng.org` → generated `lpe-ng.el`
  - Optional Claude Code tools: `lpe-ng-claude-code-ide.org` → generated `lpe-ng-claude-code-ide.el`. `lpe-ng` does NOT require `claude-code-ide`: `lpe-ng.el` never loads this module, and the module only requires `claude-code-ide` softly, in `lpe-ng-claude-code-ide-setup`. Keep it that way: never add `claude-code-ide` to `lpe-ng.el` or to `Package-Requires`.
  - Tests: `test/test.org` → generated `test/test.el`
  - Tests of the optional module: `test/test-claude-code-ide.org` → generated `test/test-claude-code-ide.el` (loaded after `test/test.el`, whose fixtures it reuses)
- **English only**: all content (code, comments, docstrings, tests, commit messages, documentation) is written in English.
- **Push only on request**: never run `git push` to `origin` (GitHub) unless explicitly asked. Do not open pull requests unless explicitly asked.

## Code Conventions
- **Naming**:
  - Public and interactive functions: `lpe-ng-XXX`. An interactive function must never be named `lpe-ng--XXX`.
  - Private, internal functions: `lpe-ng--XXX`.
- **Dependencies**: prefer native Emacs Lisp functions. Use the `f` package for file operations (see TODO).
- **Required packages**:
  ```elisp
  (require 'project)
  (require 'f)
  (require 'ob-core)
  ```
- **Babel block names**: every Babel code block name is generated with `(org-id-uuid)`.
- **Tangling**: use `:tangle` headers for code generation and `:comments link` for source documentation.

## Tests
- Each functionality has an associated test in `test/test.org` (or `test/test-claude-code-ide.org` for the optional module).
- Run the tests with `make test` (tangles the Org files, then runs ERT).

## Validation
- Run `org-lint` after modifying any Org file, and fix the reported issues.

## Status
- **Version**: 0.0.0 (WIP)
- **Completed**: project root detection, snippet loading, header generation
- **Next**: transfer and clean the functionalities of `lpe.el`
- **TODO**: replace `f.el` functions with native Emacs functions where possible

## Consistency with the Claude rules (`~/GitHub/Claude/`)
- The user's Claude Code rules describe the MCP tools of this package in ONE place: section "8. Outils lpe-ng" of `~/GitHub/Claude/rules/org-mode.md` (in French). The other rule files do not name the tools; they refer to that section.
- Keep that section consistent with `lpe-ng-claude-code-ide.org`. Any change to the tools (one added, removed or renamed, an argument changed, or a behavior the rules rely on: what is saved, what is refused, what needs the user's request) updates that section in the same piece of work. The same holds for the snippets named in section 3 of that file.
- This rule is the permission to edit that section, and only that section, from this repository. A change needed elsewhere in `~/GitHub/Claude/` is reported to the user instead.
- `~/GitHub/Claude/` is a separate repository, written in French: commit there only on request, separately, with a French commit message. Its `.md` files are tangled from `.org` sources: edit the block of `rules/org-mode.org`, and make the same change in `rules/org-mode.md`, since the `lpe_ng_*` tools of a session in this repository cannot tangle a file outside it. Tell the user, who can retangle there to check that nothing differs.
- Report the update of the rules in the summary of the work.

## Tool Use (for AI agents)
- Make exactly one tool call per response.
- Wait for its result, inspect it, and only then make the next call.
