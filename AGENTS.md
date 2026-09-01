# lpe-ng.el Project Context

## Overview
**lpe-ng.el** (next generation) is a rewrite of **lpe.el** using literate programming:
- **Source**: Only `*.org` files are modified manually
- **Generated**: `.el` files are auto-tangled from Org-mode
- **Goal**: Clean and transfer functionalities from `lpe.el` to `lpe-ng.el`

## Key Principles
- **Language**: English only
- **Dependencies**: Prefer native Emacs Lisp functions
- **Naming**:
  - Public/interactive functions: `lpe-ng-XXX`
  - Private/internal functions: `lpe-ng--XXX`

## File Structure
- **Main source**: `lpe-ng.org` (Org-mode file)
- **Generated**: `lpe-ng.el` (tangled from Org)
- **Tests**: `test/test.el` (tangled from `test/test.org`)

## Required Packages
```elisp
(require 'project)
(require 'f)
(require 'ob-core)
```

## Development Rules
1. Modify only `*.org` files
2. Use `:tangle` headers for code generation
3. Use `:comments link` for source documentation
4. Follow naming conventions strictly
5. Use `f` package functions for all file operations
6. Each functionality must have an associated test in `test/test.org`
7. **Language**: All content in `lpe-ng` must be written in English
8. **Validation**: Always run `org-lint` after modifying any Org-mode file
9. **Naming for interactive functions**: No interactive function should be named `lpe-ng--...`; they must be public and named `lpe-ng-...`
10. **Babel block names**: All Babel code block names must be generated using `(org-id-uuid)`

## Current Status
- **Version**: 0.0.0 (WIP)
- **Completed**: Basic project root detection, snippets loading, header generation
- **Next**: Transfer and clean functionalities from `lpe.el`

## TODO
- Replace `f.el` functions with Emacs native functions where possible

## Testing
- Run tests using the Makefile: `make`

## Reference
- **Old package**: `lpe.el` (see `lpe.org`)
- **New package**: `lpe-ng.el` (see `lpe-ng.org`)

## Tool-calling constraint

Always perform tool calls sequentially.

1. Call exactly one tool.
2. Wait for the tool response.
3. Inspect the response.
4. Only then make the next tool call.

Never emit multiple tool calls in the same response.
Never continue a tool operation without receiving its corresponding result.
