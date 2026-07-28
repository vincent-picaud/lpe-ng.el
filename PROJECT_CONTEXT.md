# Project Context: lpe-ng.el

## Project Overview

**lpe-ng.el** is a new generation Emacs package for literate programming. It is developed using only Org-mode files that are tangled to generate the actual Elisp code.

## Project Structure

- **Primary source**: `lpe-ng.org` - The main Org-mode file containing all documentation and code
- **Generated file**: `lpe-ng.el` - The tangled Elisp file (auto-generated from `lpe-ng.org`)
- **Version**: 0.0.0 (WIP - Work In Progress)

## Goals

The "ng" stands for "next generation" and this version aims to improve upon the existing `lpe.el` package by:
- Refactoring and cleaning up the codebase
- Improving code organization and structure
- Maintaining all existing functionality while enhancing usability

## Current State

### Completed Work
- Basic project root detection using `project.el`
- Snippets loading functionality for YASnippet
- Required package declarations (project, f, ob-core)
- Header generation for the tangled file

### Todo List
- [ ] Test `(lpe-tangle-here)` and related functions
- Fix the issue with setupfile related to directory problems

## Key Differences from lpe.el (Historical Reference)

Based on analysis of the historical `lpe.el` project:

### File Organization
- **lpe-setup-local** directory: Contains local configuration files
- **generator** directory: Contains generator code
- **generated** directory: Contains generated output files
- Setup file management for project configuration

### Core Functions in lpe.el
- `lpe-project-configuration` - Load project configuration
- `lpe-project-root` - Get project root directory
- `lpe-project-root-relative` - Get relative path from project root
- `lpe-project-name` - Get current project name
- `lpe-configurated-project-root-p` - Check if using configured project

### Directories & Files Functions
- `lpe-setup-local-dir` - Local setup directory
- `lpe-bibliography-file` - Bibliography file location
- `lpe-publish-dir` - Publish output directory
- `lpe-generator-dir` - Generator code directory
- `lpe-generated-dir` - Generated files directory
- `lpe-generated-dir-hash-file` - Hash tracking file

### File Processing Functions
- `lpe--all-files-ext` - Find all files with given extension
- `lpe--exclude-path` - Exclude files from specific paths
- `lpe-excluded-paths` - Configurable list of excluded directories
- `lpe-all-files-ext` - Main function to get filtered file list

### Tangling Functions
- `lpe-tangle-here` - Tangle current block to file
- `lpe-tangle-to-test` - Tangle to test directory
- `lpe-tangle-to-generator` - Tangle to generator directory
- `lpe-to-generated` - Get path to generated file
- `lpe-to-attachment` - Get path to attachment directory

### Directory Path Functions
- `lpe-subdir-mirror-path` - Create mirror path in subdirectory
- `lpe--normalize-ext` - Normalize file extensions
- `lpe--src-block-create-filename-with-ext` - Create filename from source block

### Testing Framework
- Uses Emacs ert (Emacs Lisp Regression Testing)
- Tests located in `tests/lpe.el`
- Test blocks can be named "test" and run with `lpe-run-test`

## Required Packages

```elisp
(require 'project)
(require 'f)
(require 'ob-core)
```

## Configuration Notes

- YASnippet snippets are loaded automatically when the package is loaded
- User must call `(with-eval-after-load 'yasnippet (lpe-ng--enable-snippets))` to enable snippets
- Project uses lexical binding

## File Header Template

```elisp
;;; lpe-ng.el --- -*- lexical-binding: t; buffer-read-only: t -*-

;; Copyright (C) 2026  Vincent Picaud

;; Author: Vincent Picaud <picaud.vincent@gmail.com>
;; Version: 0.0.0
;; Package-Requires:
;; Keywords: bibtex
;; URL: https://github.com/vincent-picaud/lpe-ng.el

;;; Commentary:
;; read-only, tangled from lpe.org

;;; Change Log:
;; Version 0.0.0 
;; * WIP !

;;; Code:
```

## Naming Conventions

- **Interactive functions (commands)** use a single dash prefix and are
  named with the `lpe-ng-` namespace, e.g. `lpe-ng-tangle-project-files`.
- **Non-interactive (internal) functions** use the double-dash `lpe-ng--`
  prefix, e.g. `lpe-ng--project-root`, `lpe-ng--files-ext`,
  `lpe-ng--exclude-path`. The double dash signals "private/internal".
- This mirrors the Emacs convention where only user-facing commands
  (those with an `(interactive)` form) keep the single-dash public name,
  while helpers are marked internal with `--`.

- **Prefer `f` package functions over built-in file primitives** whenever
  possible. The package already declares `(require 'f)`, so use `f`
  helpers consistently instead of mixing in built-ins like
  `expand-file-name`, `file-name-nondirectory`, `directory-file-name`,
  `file-directory-p`, `file-name-directory`, etc.
  - `expand-file-name`  → `f-full` / `f-expand`
  - `file-name-nondirectory` + `directory-file-name` → `f-filename`
  - `file-directory-p` → `f-directory-p`
  - `file-name-directory` → `f-dirname`
  - `concat dir "/" sub` → `f-join`
  - `f-relative`, `f-parent`, `f-ext-p`, `f-hidden-p`, `f-equal-p`,
    `f-ancestor-of-p` should be used for path math.

  Rationale: consistency with the required `f` package and cross-platform
  path handling. Built-in primitives should only be used when `f` does
  not offer an equivalent.

### Current lpe-ng function naming summary

| Function | Type | Namespace |
|----------|------|-----------|
| `lpe-ng--project-root` | internal | `--` |
| `lpe-ng--project-name` | internal | `--` |
| `lpe-ng--get-babel-block-name` | internal | `--` |
| `lpe-ng--generated-dir` / `--test-dir` / `--data-dir` | internal | `--` |
| `lpe-ng--files-ext` | internal (util) | `--` |
| `lpe-ng--exclude-path` | internal | `--` |
| `lpe-ng--files-ext-exclude-path` | internal (wrapper) | `--` |
| `lpe-ng-tangle-project-files` | **command** | `-` |

## Development Guidelines

1. All code must be written in Org-mode blocks
2. Use `:tangle` header to specify tangling behavior
3. Use `:comments link` for documenting sources
4. Tests live in `test/test.org` (tangled to `test/test.el`) and use `ert`
5. Follow the [Naming Conventions](#naming-conventions) above
6. Follow the pattern established in lpe.el for compatibility

## Next Steps

1. Implement tangle functions (lpe-tangle-here, etc.)
2. Create directory structure management
3. Implement file scanning and filtering
4. Add comprehensive test coverage
5. Document all functions with proper docstrings
