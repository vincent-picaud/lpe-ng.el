# lpe-ng.el Project Context

## Overview
**lpe-ng.el** (next generation) is a rewrite of **lpe.el** using literate programming.
Goal: clean up and transfer the functionalities of `lpe.el` (see `lpe.org`) to `lpe-ng.el` (see `lpe-ng.org`).

## Workflow
- **Literate programming only**: all code is written in `*.org` files and tangled afterwards. The generated `.el` files are never edited by hand; regenerate them by tangling (`make`).
- **Files**:
  - Main source: `lpe-ng.org` → generated `lpe-ng.el`
  - Tests: `test/test.org` → generated `test/test.el`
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
- Each functionality has an associated test in `test/test.org`.
- Run the tests with `make test` (tangles the Org files, then runs ERT).

## Validation
- Run `org-lint` after modifying any Org file, and fix the reported issues.

## Status
- **Version**: 0.0.0 (WIP)
- **Completed**: project root detection, snippet loading, header generation
- **Next**: transfer and clean the functionalities of `lpe.el`
- **TODO**: replace `f.el` functions with native Emacs functions where possible

## Tool Use (for AI agents)
- Make exactly one tool call per response.
- Wait for its result, inspect it, and only then make the next call.
