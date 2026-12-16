;;; lpe-ng.el --- Literate programming with Org mode -*- lexical-binding: t; buffer-read-only: t -*-

;; Copyright (C) 2026  Vincent Picaud
;; SPDX-License-Identifier: MIT

;; Author: Vincent Picaud <picaud.vincent@gmail.com>
;; Version: 0.0.0
;; Package-Requires: ((emacs "29.1") (org "9.6") (f "0.20.0") (yasnippet "0.14.0"))
;; Keywords: convenience tools
;; URL: https://github.com/vincent-picaud/lpe-ng.el

;;; Commentary:
;; Read-only file, tangled from lpe-ng.org.

;;; Change Log:
;; Version 0.0.0 
;; * WIP !

;;; Code:
(require 'project)
(require 'f)
(require 'org)
(require 'cl-lib)
(require 'ucs-normalize)
(require 'ob-core)
(require 'ob-tangle)
(require 'org-id)
(require 'ox-html)
(require 'ox-publish)
(require 'ox-org)
(require 'oc)
(require 'yasnippet)

;; [[file:lpe-ng.org::39827be5-d191-44ed-9001-e27788f9fa63][39827be5-d191-44ed-9001-e27788f9fa63]]
(defgroup lpe-ng nil
  "Literate programming with Org mode."
  :group 'convenience)
;; 39827be5-d191-44ed-9001-e27788f9fa63 ends here

;; [[file:lpe-ng.org::ab98c7f3-87d4-4bb0-b15a-681f3450493e][ab98c7f3-87d4-4bb0-b15a-681f3450493e]]
(defcustom lpe-ng-generated-dir "generated"
  "Directory name (relative to project root) for generated files."
  :type 'string
  :group 'lpe-ng)

(defcustom lpe-ng-test-dir "test"
  "Directory name (relative to project root) for tests."
  :type 'string
  :group 'lpe-ng)

(defcustom lpe-ng-data-dir "data"
  "Directory name (relative to project root) for data files."
  :type 'string
  :group 'lpe-ng)

(defcustom lpe-ng-publish-dir "doc"
  "Directory name (relative to project root) for org-mode publish."
  :type 'string
  :group 'lpe-ng)

(defcustom lpe-ng-publish-home-url nil
  "URL of the home page of the published project.
It is the target of the \"Home\" and \"Up\" links of each page.  When
nil, it is the local index.html file of `lpe-ng-publish-dir'.  Set it
to the URL of the site when the pages are served online, for instance
on GitHub Pages."
  :type '(choice (const :tag "Local index.html" nil) string)
  :group 'lpe-ng)

(defcustom lpe-ng-sandbox-dir "sandbox"
  "Directory name (relative to project root) for demos and prototypes."
  :type 'string
  :group 'lpe-ng)
;; ab98c7f3-87d4-4bb0-b15a-681f3450493e ends here

;; [[file:lpe-ng.org::541e4d04-9cd7-484e-8d09-ae1e2310b0f6][541e4d04-9cd7-484e-8d09-ae1e2310b0f6]]
(defun lpe-ng-generated-dir ()
  "Current generated dir."
  (f-expand lpe-ng-generated-dir (lpe-ng-project-root)))

(defun lpe-ng-test-dir ()
  "Return absolute path to test dir."
  (f-expand lpe-ng-test-dir (lpe-ng-project-root)))

(defun lpe-ng-data-dir ()
  "Return absolute path to data dir."
  (f-expand lpe-ng-data-dir (lpe-ng-project-root)))

(defun lpe-ng-publish-dir ()
  "Return absolute path to doc dir."
  (f-expand lpe-ng-publish-dir (lpe-ng-project-root)))

(defun lpe-ng-sandbox-dir ()
  "Return absolute path to sandbox dir."
  (f-expand lpe-ng-sandbox-dir (lpe-ng-project-root)))
;; 541e4d04-9cd7-484e-8d09-ae1e2310b0f6 ends here

;; [[file:lpe-ng.org::2f4d3eea-a43a-47f0-8897-118a249908fa][2f4d3eea-a43a-47f0-8897-118a249908fa]]
(defcustom lpe-ng-excluded-paths '("lpe-setup" ".git" "tmp")
  "List of paths to ignore in operation like tangle or execute."
  :type '(repeat string)
  :group 'lpe-ng)
;; 2f4d3eea-a43a-47f0-8897-118a249908fa ends here

;; [[file:lpe-ng.org::5c1e0a4e-3b7d-4f8a-9d2e-6a1b8c7f2e10][5c1e0a4e-3b7d-4f8a-9d2e-6a1b8c7f2e10]]
(defcustom lpe-ng-bibliography-file "~/GitHub/SmartNotes/bibliography/bibliography.bib"
    "BibTeX file used as the global bibliography when publishing the project.
When nil, the value of `org-cite-global-bibliography' is left unchanged."
    :type '(choice (const :tag "None" nil) file)
    :group 'lpe-ng)
;; 5c1e0a4e-3b7d-4f8a-9d2e-6a1b8c7f2e10 ends here

;; [[file:lpe-ng.org::lpe-ng--get-babel-block-lang][lpe-ng--get-babel-block-lang]]
(defun lpe-ng--get-babel-block-lang ()
  "Return the language of the Babel block at point."
  (car (org-babel-get-src-block-info t)))
;; lpe-ng--get-babel-block-lang ends here

;; [[file:lpe-ng.org::5a1070e3-4f1b-453d-bc21-2a25201cce12][5a1070e3-4f1b-453d-bc21-2a25201cce12]]
(defun lpe-ng--get-language-ext-lang-from-string (lang)
  "Return file extension associated to LANG, a string."
  (let ((a (assoc lang org-babel-tangle-lang-exts)))
    (cdr a)))

(defun lpe-ng--get-language-ext-lang-from-symbol (lang-as-symbol)
  "Return file extension associated to LANG, a symbol"
  (lpe-ng--get-language-ext-lang-from-string (symbol-name lang-as-symbol)))
;; 5a1070e3-4f1b-453d-bc21-2a25201cce12 ends here

;; [[file:lpe-ng.org::lpe-ng--get-babel-block-lang-ext][lpe-ng--get-babel-block-lang-ext]]
(defun lpe-ng--get-babel-block-lang-ext ()
  "Return file extension associated with the Babel block's language."
  (lpe-ng--get-language-ext-lang-from-string (lpe-ng--get-babel-block-lang)))
;; lpe-ng--get-babel-block-lang-ext ends here

;; [[file:lpe-ng.org::1609827c-354f-4470-9b1b-ffeb134f484f][1609827c-354f-4470-9b1b-ffeb134f484f]]
(defun lpe-ng--src-block-create-filename-with-ext (&optional filename ext)
  "Create tangled filename (as absolute path).
If FILENAME is nil, use buffer-file-name (absolute path).
If EXT is nil, use the one deduced by language."
  (let ((filename (or filename (f-no-ext (buffer-file-name))))
        (ext (or ext (lpe-ng--get-babel-block-lang-ext))))
    (concat filename "." ext)))
;; 1609827c-354f-4470-9b1b-ffeb134f484f ends here

;; [[file:lpe-ng.org::d28621dd-df48-45fb-8dc0-e87d3c30fd21][d28621dd-df48-45fb-8dc0-e87d3c30fd21]]
(defun lpe-ng--get-babel-block-name ()
  "Return the name field of the Babel block at point."
  (let ((info (org-babel-get-src-block-info t)))
    (nth 4 info)))
;; d28621dd-df48-45fb-8dc0-e87d3c30fd21 ends here

;; [[file:lpe-ng.org::91e330e9-275b-4046-9887-a1daa153a310][91e330e9-275b-4046-9887-a1daa153a310]]
(defvar lpe-ng--linting nil
  "Non-nil while `org-lint' runs.  Never set it by hand.

Why this variable exists: `org-lint' evaluates the Lisp forms of the
Babel header arguments.  Its checker `org-lint-wrong-header-argument'
calls `org-babel-parse-header-arguments' without NO-EVAL, with point
at the beginning of the buffer instead of inside the source block.  A
header such as :file (lpe-ng-to-generated-rel \"png\") then calls
`lpe-ng--get-babel-block-name-err' while point is not on a named
block, and the error it raises aborts the whole `org-lint' run.

Effect: while this variable is non-nil and the block at point has no
name, `lpe-ng--get-babel-block-name-err' returns
`lpe-ng--linting-block-name' instead of raising its error.  The file
names built from this placeholder are never used, since `org-lint'
executes no block; `lpe-ng-to-generated' may still create the
generated/ subdirectory of the Org file.  When this variable is nil,
as during evaluation, export or tangling, the error is raised as
before.

The advice `lpe-ng--org-lint-advice' binds this variable to t around
every call to `org-lint': \\[org-lint], and the `lpe_ng_org_lint' tool
of `lpe-ng-claude-code-ide'.")

(defconst lpe-ng--linting-block-name "lint-placeholder"
  "Block name returned by `lpe-ng--get-babel-block-name-err' inside `org-lint'.
See `lpe-ng--linting'.")
;; 91e330e9-275b-4046-9887-a1daa153a310 ends here

;; [[file:lpe-ng.org::a7a8f8ec-e590-45dd-9e04-31be5135d33a][a7a8f8ec-e590-45dd-9e04-31be5135d33a]]
(defun lpe-ng--get-babel-block-name-err ()
  "Return the name of the Babel block at point, or raise an error.
When the block has no name and `lpe-ng--linting' is non-nil, that is
inside `org-lint', return `lpe-ng--linting-block-name' instead of
raising the error.  See `lpe-ng--linting' for the reason."
  (let ((babel-block-name (lpe-ng--get-babel-block-name)))
    (cond (babel-block-name babel-block-name)
          (lpe-ng--linting lpe-ng--linting-block-name)
          (t (error "Babel src block does not have #+name %s:%d)"
                    (or (buffer-file-name) (buffer-name))
                    (line-number-at-pos (point)))))))
;; a7a8f8ec-e590-45dd-9e04-31be5135d33a ends here

;; [[file:lpe-ng.org::9eaa5e0b-90fb-4985-bed7-634ee0ebf2ac][9eaa5e0b-90fb-4985-bed7-634ee0ebf2ac]]
(defun lpe-ng--org-lint-advice (orig-fun &rest args)
  "Call `org-lint' (ORIG-FUN) with ARGS and `lpe-ng--linting' bound to t.
See `lpe-ng--linting' for the reason.  Register the checkers of
`lpe-ng' first (see `lpe-ng--org-lint-add-checkers')."
  (lpe-ng--org-lint-add-checkers)
  (let ((lpe-ng--linting t))
    (apply orig-fun args)))

(advice-add 'org-lint :around #'lpe-ng--org-lint-advice)
;; 9eaa5e0b-90fb-4985-bed7-634ee0ebf2ac ends here

;; [[file:lpe-ng.org::01f9dcb6-e589-4566-a667-ea8043c72dd3][01f9dcb6-e589-4566-a667-ea8043c72dd3]]
(declare-function org-lint-add-checker "org-lint")
(declare-function org-lint-checker-name "org-lint")
(defvar org-lint--checkers)

(defconst lpe-ng--latex-label-regexp "\\\\label{\\([^}]+\\)}"
  "Regexp matching a LaTeX \\label.  Group 1 is the key.")

(defconst lpe-ng--latex-ref-regexp "\\\\\\(?:eq\\)?ref{\\([^}]+\\)}"
  "Regexp matching a LaTeX \\ref or \\eqref.  Group 1 is the key.")

(defun lpe-ng--latex-keys (ast regexp)
  "Return the keys matched by REGEXP in the LaTeX of the parse tree AST.
Only LaTeX environments and LaTeX fragments are searched, so that
source blocks, example blocks and verbatim text are ignored.  Group 1
of REGEXP is the key.  Return a list of (KEY . POSITION), in the order
of the buffer."
  (let (keys)
    (org-element-map ast '(latex-environment latex-fragment)
      (lambda (element)
        (let ((value (org-element-property :value element))
              (start (or (org-element-property :post-affiliated element)
                         (org-element-property :begin element)))
              (from 0))
          (while (string-match regexp value from)
            (push (cons (match-string 1 value)
                        (+ start (match-beginning 0)))
                  keys)
            (setq from (match-end 0))))))
    (nreverse keys)))

(defun lpe-ng--org-lint-latex-labels (ast)
  "Check the LaTeX labels and references of the parse tree AST.
Checker of `org-lint'.  Report a \\ref or \\eqref whose key has no
\\label in the file, and a \\label whose key is already used by a
previous \\label.  Return a list of (POSITION MESSAGE)."
  (let ((labels (make-hash-table :test #'equal))
        reports)
    (dolist (label (lpe-ng--latex-keys ast lpe-ng--latex-label-regexp))
      (if (gethash (car label) labels)
          (push (list (cdr label)
                      (format "Duplicate \\label{%s}" (car label)))
                reports)
        (puthash (car label) t labels)))
    (dolist (ref (lpe-ng--latex-keys ast lpe-ng--latex-ref-regexp))
      (unless (gethash (car ref) labels)
        (push (list (cdr ref)
                    (format "No \\label{%s} for this reference" (car ref)))
              reports)))
    (sort reports (lambda (a b) (< (car a) (car b))))))

(defun lpe-ng--org-lint-add-checkers ()
  "Register the `org-lint' checkers of `lpe-ng'.
Called by `lpe-ng--org-lint-advice' before each run of `org-lint'.
Registering a checker again replaces it."
  (require 'org-lint)
  (org-lint-add-checker 'lpe-ng-latex-labels
    "Report \\ref or \\eqref without \\label, and duplicate \\label"
    #'lpe-ng--org-lint-latex-labels
    :trust 'high))
;; 01f9dcb6-e589-4566-a667-ea8043c72dd3 ends here

;; [[file:lpe-ng.org::714ecfbd-6694-4a4a-9e30-2a123927c0d4][714ecfbd-6694-4a4a-9e30-2a123927c0d4]]
(defun lpe-ng-unload-function ()
  "Remove the advice of `org-lint' and the checkers installed by `lpe-ng'.
Called by `unload-feature'.  Return nil, so that `unload-feature' also
performs its standard unloading."
  (advice-remove 'org-lint #'lpe-ng--org-lint-advice)
  (when (boundp 'org-lint--checkers)
    (setq org-lint--checkers
          (seq-remove (lambda (checker)
                        (eq (org-lint-checker-name checker)
                            'lpe-ng-latex-labels))
                      org-lint--checkers)))
  nil)
;; 714ecfbd-6694-4a4a-9e30-2a123927c0d4 ends here

;; [[file:lpe-ng.org::ae8e4a05-45d0-42ef-8256-5e81617c49cc][ae8e4a05-45d0-42ef-8256-5e81617c49cc]]
(defun lpe-ng--org-entry-get (prop &optional str)
  "Get the value associated with a specified property for the current Org mode entry.

This function retrieves the value of the property named PROP for the current Org mode entry.
If STR is provided, it is used as a regular expression to extract a specific part of the property value.

Example usage:
\(lpe-ng--org-entry-get \"header-args:julia-vterm\" :tangle)
\(lpe-ng--org-entry-get \"DIR\")"
  
  (let ((prop-result (org-entry-get nil prop t))) ; t can be replaced by org-attach-use-inheritance
    (when prop-result
      (if (not str)
          prop-result
        (cdr (assoc str (org-babel-parse-header-arguments prop-result)))))))
;; ae8e4a05-45d0-42ef-8256-5e81617c49cc ends here

;; [[file:lpe-ng.org::lpe-ng--subdir-mirror-path][lpe-ng--subdir-mirror-path]]
(defun lpe-ng--subdir-mirror-path (dest-dir path)
  "Turn project/XXX/filename into project/DEST-DIR/XXX/filename.
More in detail, project-root relative PATH is computed and appended to DEST-DIR."
  (let ((my-project-root (lpe-ng-project-root)))
    (f-full (f-join dest-dir (f-relative path my-project-root)))))
;; lpe-ng--subdir-mirror-path ends here

;; [[file:lpe-ng.org::55829d05-afad-4f62-a693-4268bdcd3cbf][55829d05-afad-4f62-a693-4268bdcd3cbf]]
(defun lpe-ng--normalize-path (paths)
  "Normalize PATHS to absolute paths and filter to current project.
Relative paths are resolved from the project root.
Only existing files under the current project root are returned."
  (let ((project-root (lpe-ng-project-root)))
    (when project-root
      (cl-loop for path in paths
               for abs-path = (f-full (expand-file-name path project-root))
               when (and (file-exists-p abs-path)
                         (f-ancestor-of-p project-root abs-path))
               collect abs-path))))
;; 55829d05-afad-4f62-a693-4268bdcd3cbf ends here

;; [[file:lpe-ng.org::c4c4294b-6f39-4aec-b4f6-e6acf84caa11][c4c4294b-6f39-4aec-b4f6-e6acf84caa11]]
(defun lpe-ng--exclude-path (file-list excluded-paths)
  "Exclude files in EXCLUDED-PATHS from FILE-LIST.
All returned paths are absolute."
  (let ((files (lpe-ng--normalize-path file-list))
        (excluded (lpe-ng--normalize-path excluded-paths)))
    (cl-remove-if
     (lambda (file)
       (cl-some (lambda (path)
                  (or (f-equal-p file path)
                      (f-ancestor-of-p path file)))
                excluded))
     files)))
;; c4c4294b-6f39-4aec-b4f6-e6acf84caa11 ends here

;; [[file:lpe-ng.org::5c66ca33-9654-460f-afe2-f1b50e08728c][5c66ca33-9654-460f-afe2-f1b50e08728c]]
(defun lpe-ng-project-root ()
  "Return the project root directory as an absolute path.
Returns nil if not in a project."
  (let ((project (project-current)))
    (when project
      (let ((root (project-root project)))
        (when (f-directory-p root)
          (f-full root))))))
;; 5c66ca33-9654-460f-afe2-f1b50e08728c ends here

;; [[file:lpe-ng.org::0fd8c5a2-1c6b-4f3a-9b7e-2e8a1f4d6c10][0fd8c5a2-1c6b-4f3a-9b7e-2e8a1f4d6c10]]
(defun lpe-ng-project-name ()
  "Return the current project name (basename of the project root).
Returns nil if not in a project."
  (let ((root (lpe-ng-project-root)))
    (when root
      (f-filename root))))
;; 0fd8c5a2-1c6b-4f3a-9b7e-2e8a1f4d6c10 ends here

;; [[file:lpe-ng.org::lpe-ng-tangle-here][lpe-ng-tangle-here]]
(defun lpe-ng-tangle-here (&optional filename ext)
  "Tangle Babel source block here, taking into account language extension.
Usage example:
#+begin_src julia :tangle (lpe-ng-tangle-here)
  # ...
#+end_src

With EXT, the name is computed from the current buffer, without a Babel
block, so it also works in a file-level property line:
#+property: header-args:julia :tangle (lpe-ng-tangle-here nil \"jl\")"
  (lpe-ng--src-block-create-filename-with-ext filename ext))
;; lpe-ng-tangle-here ends here

;; [[file:lpe-ng.org::lpe-ng-tangle-to-test][lpe-ng-tangle-to-test]]
(defun lpe-ng-tangle-to-test (&optional filename ext)
  "Tangle Babel source block into test/ dir, taking into account language extension.
Usage example:
#+begin_src julia :tangle (lpe-ng-tangle-to-test)
  # ...
#+end_src"
  (lpe-ng--subdir-mirror-path (lpe-ng-test-dir) (lpe-ng--src-block-create-filename-with-ext filename ext)))
;; lpe-ng-tangle-to-test ends here

;; [[file:lpe-ng.org::lpe-ng-to-generated][lpe-ng-to-generated]]
(defun lpe-ng-to-generated (ext)
  "Generate a filename with EXT as extension (to be stored in generated/ dir).
Usage example:
#+name: XXX
#+begin_src julia :tangle no :var file=(lpe-ng-to-generated \"png\")
  ,# ...
#+end_src
If there is no Babel block name, an error is raised."
  (let ((babel-block-name (lpe-ng--get-babel-block-name-err)))
    (let* ((my-filename (f-join (f-parent (buffer-file-name)) (concat (f-base (buffer-file-name)) "--" babel-block-name "." ext)))
           (my-path-filename (lpe-ng--subdir-mirror-path (lpe-ng-generated-dir) my-filename))
           (my-path (f-parent my-path-filename)))
      (unless (f-dir-p my-path)
        (f-mkdir-full-path my-path))
      my-path-filename)))

(defun lpe-ng-to-generated-rel (ext)
  "Return a relative path for =lpe-ng-to-generated=.
For a reason I ignore, it's more robust to use relative paths for Org mode export.
In particular, this is required when publishing."
  (f-relative (lpe-ng-to-generated ext) (f-parent (f-this-file))))
;; lpe-ng-to-generated ends here

;; [[file:lpe-ng.org::e7e9f275-e526-4f36-b328-2e5edd73bf5a][e7e9f275-e526-4f36-b328-2e5edd73bf5a]]
(defun lpe-ng-get-DIR ()
  "Return DIR directoy, nil if it does not exist."
  (org-entry-get nil "DIR" t))
;; e7e9f275-e526-4f36-b328-2e5edd73bf5a ends here

;; [[file:lpe-ng.org::3c70b73f-aeb0-405b-a610-b87f95c5a32a][3c70b73f-aeb0-405b-a610-b87f95c5a32a]]
(defun lpe-ng-to-DIR (ext)
  "Generate a filename with EXT as extension (to be stored in DIR/).
DIR is retrieved from the current Org entry's DIR property.
The filename is built from the current buffer's filename and the Babel block name.
Raises an error if DIR property is missing or if the Babel block has no name."
  (let ((dir (lpe-ng-get-DIR))
        (babel-block-name (lpe-ng--get-babel-block-name-err)))
    (unless (and dir (stringp dir) (not (string-empty-p dir)))
      (user-error "DIR property is missing or empty for the current Org entry"))
    (f-join dir
            (concat (f-base (buffer-file-name))
                    "--"
                    babel-block-name
                    "." ext))))

(defun lpe-ng-to-DIR-rel (ext)
  "Return a relative path for =lpe-ng-to-DIR=."
  (f-relative (lpe-ng-to-DIR ext) (f-parent (f-this-file))))
;; 3c70b73f-aeb0-405b-a610-b87f95c5a32a ends here

;; [[file:lpe-ng.org::c9937d29-ef70-421b-885c-21c3f460a4bd][c9937d29-ef70-421b-885c-21c3f460a4bd]]
(defun lpe-ng-files-ext (&optional ext)
  "Find all project files given their EXT as a string.
If ext is nil return files having any extension
In all cases, ignore hidden files (too dangerous, .git, etc...).
Hidden means hidden *relative to the project root*: a project located
below a hidden directory (e.g. ~/.emacs.d/) is still fully scanned."
  (let ((my-project-root (lpe-ng-project-root)))
    (when my-project-root
      ;; f-files return absolute paths
      (f-files my-project-root
	       (lambda (file)
		 (and
		  (f-ext-p file ext)
		  (not (f-hidden-p (f-relative file my-project-root) 'any)))) t))))
;; c9937d29-ef70-421b-885c-21c3f460a4bd ends here

;; [[file:lpe-ng.org::771a42c6-0a7f-4c0d-afde-27ce56315d81][771a42c6-0a7f-4c0d-afde-27ce56315d81]]
(defun lpe-ng-files-ext-exclude-path (&optional ext excluded-paths)
  "Return the filtered list of file having a given EXT."
  (let ((ext (or ext "org"))
	(excluded-paths (or excluded-paths lpe-ng-excluded-paths)))
    (lpe-ng--exclude-path (lpe-ng-files-ext ext) excluded-paths)))
;; 771a42c6-0a7f-4c0d-afde-27ce56315d81 ends here

;; [[file:lpe-ng.org::a8c5ffaa-14ca-40d8-b880-3ad76a2b1df0][a8c5ffaa-14ca-40d8-b880-3ad76a2b1df0]]
(defun lpe-ng--named-blocks ()
  "Collect names of named Babel source blocks in the current Org buffer."
  (let ((case-fold-search t)
        names)
    (save-excursion
      (goto-char (point-min))
      (while (re-search-forward
              "^[ \t]*#\\+name:[ \t]*\\([^ \t\n]+\\)[ \t]*$"
              nil t)
        (let ((name (match-string-no-properties 1)))
          (forward-line 1)
          (when (looking-at
                 "\\(?:[ \t]*#\\+[[:alnum:]_]+:.*\n\\)*[ \t]*#\\+begin_src\\(?:[ \t]\\|$\\)")
            (push name names))))
      (nreverse names))))
;; a8c5ffaa-14ca-40d8-b880-3ad76a2b1df0 ends here

;; [[file:lpe-ng.org::3f703abe-7db3-45cb-9b7e-80ea880d8854][3f703abe-7db3-45cb-9b7e-80ea880d8854]]
(defun lpe-ng--org-files-named-blocks (&optional ext excluded-paths)
  "Return an alist mapping each file to its named Babel blocks."
  (let ((files (lpe-ng-files-ext-exclude-path
		(or ext "org")
		(or excluded-paths lpe-ng-excluded-paths))))
    (with-temp-buffer
      (mapcar
       (lambda (file)
	 (erase-buffer)
	 (insert-file-contents file)
	 (cons file (lpe-ng--named-blocks)))
       files))))
;; 3f703abe-7db3-45cb-9b7e-80ea880d8854 ends here

;; [[file:lpe-ng.org::77665cfe-96b1-48b1-ab2c-f229e13e4e68][77665cfe-96b1-48b1-ab2c-f229e13e4e68]]
(defun lpe-ng-org-check-duplicate-block-names (&optional ext excluded-paths)
  "Report the Babel block names used by several blocks of the project.
The blocks may be in the same Org file or in different ones. EXT and
EXCLUDED-PATHS select the files, as in `lpe-ng-files-ext-exclude-path'.
Return an alist mapping each duplicate name to the files of its blocks,
sorted, a file appearing once per block; nil if there is no duplicate."
  (interactive)
  (let ((root (lpe-ng-project-root))
        groups)
    (dolist (file-entry (sort (lpe-ng--org-files-named-blocks ext excluded-paths)
                              (lambda (x y) (string< (car x) (car y)))))
      (dolist (name (cdr file-entry))
        (let ((group (assoc name groups)))
          (if group
              (setcdr group (cons (car file-entry) (cdr group)))
            (push (list name (car file-entry)) groups)))))
    (let ((duplicates
           (nreverse
            (cl-loop for (name . files) in groups
                     when (cdr files)
                     collect (cons name (reverse files))))))
      (if duplicates
          (message "Duplicate Babel block names: %s"
                   (mapconcat
                    (lambda (entry)
                      (format "%s (%s)"
                              (car entry)
                              (mapconcat (lambda (file) (file-relative-name file root))
                                         (cdr entry) ", ")))
                    duplicates "; "))
        (message "No duplicate Babel block names found."))
      duplicates)))
;; 77665cfe-96b1-48b1-ab2c-f229e13e4e68 ends here

;; [[file:lpe-ng.org::95ad4623-9173-46d0-b9c9-ee09eb5b516b][95ad4623-9173-46d0-b9c9-ee09eb5b516b]]
(defun lpe-ng-create-DIR-property ()
  "Create a directory from buffer-filename and add DIR property at file level.
The created DIR is a *relative* filename."
  (interactive)
  (when (buffer-file-name)
    (let ((dir-name (f-relative (f-no-ext (buffer-file-name)))))
      (unless (f-dir-p dir-name) (f-mkdir dir-name))
      (save-excursion
        (goto-char (point-min))
        (org-set-property "DIR" dir-name)))))
;; 95ad4623-9173-46d0-b9c9-ee09eb5b516b ends here

;; [[file:lpe-ng.org::aac85928-3fbc-485b-92a4-27f642890c57][aac85928-3fbc-485b-92a4-27f642890c57]]
(defun lpe-ng--tangle-file (file)
  "Tangle the Org FILE, and return the list of the produced files.
If a buffer visits FILE, deactivate its mark first: an active region
makes the tangling fail. Refresh its in-buffer settings too, so that
its #+property lines are read again: a revert that keeps the major
mode does not read them."
  (let ((buffer (find-buffer-visiting file)))
    (when buffer
      (with-current-buffer buffer
        (deactivate-mark t)
        (when (derived-mode-p 'org-mode)
          (org-set-regexps-and-options)))))
  (org-babel-tangle-file file))
;; aac85928-3fbc-485b-92a4-27f642890c57 ends here

;; [[file:lpe-ng.org::86b56b85-4a36-4040-8a49-4ba55b572b60][86b56b85-4a36-4040-8a49-4ba55b572b60]]
(defun lpe-ng-tangle-project-files ()
 "Tangle all files of the current project.
Deactivate the mark of the buffers visiting them first.
Print the number of produced files and of processed Org files, and
return the number of produced files."
 (interactive)
 (let* ((my-project-org-files (lpe-ng-files-ext-exclude-path "org"))
        (tangled-lists (mapcar #'lpe-ng--tangle-file my-project-org-files))
        (total-files (apply '+ (mapcar (lambda (l) (length (delq nil l))) tangled-lists))))
   (message "lpe-ng: tangled %d file(s) from %d Org file(s)"
            total-files (length my-project-org-files))
    total-files))
;; 86b56b85-4a36-4040-8a49-4ba55b572b60 ends here

;; [[file:lpe-ng.org::c42dbdbb-a570-4554-ab0e-2f75b5a28028][c42dbdbb-a570-4554-ab0e-2f75b5a28028]]
(defun lpe-ng--buffer-in-project-p (root &optional buffer)
  "Return non-nil if BUFFER visits a file below the directory ROOT.
BUFFER defaults to the current buffer."
  (let ((file (buffer-file-name (or buffer (current-buffer)))))
    (and file
         (string-prefix-p (file-name-as-directory (expand-file-name root))
                          (expand-file-name file)))))
;; c42dbdbb-a570-4554-ab0e-2f75b5a28028 ends here

;; [[file:lpe-ng.org::f051691c-6de0-472a-85d0-13818a8ff8f5][f051691c-6de0-472a-85d0-13818a8ff8f5]]
(defun lpe-ng--result-src-block-p ()
  "Return non-nil if the source block at point is the result of another block.
Such a block carries the affiliated keyword #+RESULTS:, as produced by
:wrap src LANG. It is output, not code to execute."
  (let ((element (org-element-at-point)))
    (and (eq (org-element-type element) 'src-block)
         (org-element-property :results element)
         t)))
;; f051691c-6de0-472a-85d0-13818a8ff8f5 ends here

;; [[file:lpe-ng.org::4def9cfe-de01-4e41-beb4-91d941e3b58a][4def9cfe-de01-4e41-beb4-91d941e3b58a]]
(defun lpe-ng--run-files (files)
  "Execute all Org Babel code blocks of the Org FILES.
Skip the results wrapped as source blocks (see
`lpe-ng--result-src-block-p').
Continue processing if an error occurs in an individual block.
Save the files whose results changed.
Return a plist (:success N :errors N :skipped N :messages LIST), where
LIST holds one message per failed block, in execution order."
  (let ((messages nil)
        (success-count 0)
        (error-count 0)
        (skipped-count 0))
    (dolist (file files)
      (message ">> Processing %s" file)
      (with-current-buffer (find-file-noselect file)
        (org-babel-map-src-blocks nil
          (if (lpe-ng--result-src-block-p)
              (cl-incf skipped-count)
            (condition-case err
                (progn
                  (org-babel-execute-src-block)
                  (cl-incf success-count))
              (error
               (cl-incf error-count)
               (push
                (format "Error %s:%d : %s"
                        file
                        (line-number-at-pos)
                        (error-message-string err))
                messages)))))
        (when (buffer-modified-p)
          (save-buffer))))
    (list :success success-count
          :errors error-count
          :skipped skipped-count
          :messages (nreverse messages))))
;; 4def9cfe-de01-4e41-beb4-91d941e3b58a ends here

;; [[file:lpe-ng.org::7a809af0-d716-428d-b2b5-6dc2e06e34d9][7a809af0-d716-428d-b2b5-6dc2e06e34d9]]
(defun lpe-ng-run-project-files (&optional dir)
  "Execute all Org Babel code blocks in the Org files of the current project.
Only the Org files below the directory DIR are executed. DIR is
absolute, or relative to the project root; nil means the project
root. Interactively, ask for DIR, the project root by default.
Signal a user error if DIR is not a directory of the project.
Before running, save the modified buffers of the project (only them).
Skip the results wrapped as source blocks (see
`lpe-ng--result-src-block-p').
Continue processing if an error occurs in an individual block.
After running, save the project files whose results changed.
At the end, report the number of successful, failed and skipped blocks.
Return t if all blocks were executed without errors, nil otherwise."
  (interactive
   (let ((root (lpe-ng-project-root)))
     (unless root
       (user-error "Not in a project..."))
     (list (read-directory-name "Execute the Org files below: " root root t))))
  (let ((my-project-root (lpe-ng-project-root)))
    (unless my-project-root
      (user-error "Not in a project..."))
    (let ((dir (file-name-as-directory
                (expand-file-name (or dir my-project-root) my-project-root))))
      (unless (and (file-directory-p dir)
                   (string-prefix-p (file-name-as-directory
                                     (expand-file-name my-project-root))
                                    dir))
        (user-error "Not a directory of the project: %s" dir))
      (save-some-buffers t (lambda () (lpe-ng--buffer-in-project-p my-project-root)))
      (let ((report (lpe-ng--run-files
                     (seq-filter (lambda (file)
                                   (string-prefix-p dir (expand-file-name file)))
                                 (lpe-ng-files-ext-exclude-path "org")))))
        (message
         "Summary: %d block(s) executed successfully, %d block(s) with errors, %d block(s) skipped"
         (plist-get report :success)
         (plist-get report :errors)
         (plist-get report :skipped))
        (when (plist-get report :messages)
          (message "%s" (string-join (plist-get report :messages) "\n")))
        (zerop (plist-get report :errors))))))
;; 7a809af0-d716-428d-b2b5-6dc2e06e34d9 ends here

;; [[file:lpe-ng.org::4f6d8cd3-395c-40e9-98f0-3bd890923417][4f6d8cd3-395c-40e9-98f0-3bd890923417]]
(defun lpe-ng-run-test ()
  "Execute the src block named \"test\", if the buffer has one."
  (interactive)
  (let ((pos (org-babel-find-named-block "test")))
    (when pos
      (goto-char pos)
      (org-babel-execute-src-block))))
;; 4f6d8cd3-395c-40e9-98f0-3bd890923417 ends here

;; [[file:lpe-ng.org::76fcddda-7d4c-4154-8f37-220bae2e5384][76fcddda-7d4c-4154-8f37-220bae2e5384]]
(defun lpe-ng-run-test-project-files ()
  "Run all test block of a project"
  (interactive)
  (let ((my-project-root (lpe-ng-project-root)))
    (unless my-project-root
      (user-error "Not in a project..."))
    (save-some-buffers t (lambda () (lpe-ng--buffer-in-project-p my-project-root)))
    (let ((my-project-org-files (lpe-ng-files-ext-exclude-path "org")))
      (dolist (file my-project-org-files)
        (message ">> Processing %s" file)
        (with-current-buffer (find-file-noselect file)
          (lpe-ng-run-test)))
      (message "lpe-ng: executed test blocks in %d file(s)" (length my-project-org-files)))))
;; 76fcddda-7d4c-4154-8f37-220bae2e5384 ends here

;; [[file:lpe-ng.org::4cdd699a-cbcf-48ad-b39c-c2b95c0cc936][4cdd699a-cbcf-48ad-b39c-c2b95c0cc936]]
(defun lpe-ng-find-file-at-point-with-line ()
"Visit file at point and go to its line number, if specified."
(interactive)
(let ((file (thing-at-point 'filename t)))
  (unless file
    (user-error "Cannot find file at point"))
  (find-file-at-point)
  (when (string-match ":\\([0-9]+\\)$" file)
    (goto-char (point-min))
    (forward-line (1- (string-to-number (match-string 1 file)))))))
;; 4cdd699a-cbcf-48ad-b39c-c2b95c0cc936 ends here

;; [[file:lpe-ng.org::b0f5ee4f-0a09-410e-b8f2-45e07803cfb6][b0f5ee4f-0a09-410e-b8f2-45e07803cfb6]]
(defun lpe-ng-org-babel-tangle-jump-to-src ()
  "Jump to the tangled source corresponding to the current Org src block."
  (interactive)
  (if (org-in-src-block-p)
      (let* ((source-line
              (save-restriction
		(widen)
		(let ((body-start
                       (save-excursion
			 (goto-char (org-babel-where-is-src-block-head))
			 (forward-line 1)
			 (point))))
                  (- (line-number-at-pos)
                     (line-number-at-pos body-start)))))
             (block-info (org-babel-tangle-single-block 1 'only-this-block))
             (header (car block-info))
             (tangled-file (car header))
             (lang (caadr header))
             (buffer (nth 2 (cadr header)))
             (org-id (nth 3 (cadr header)))
             (source-name (nth 4 (cadr header)))
             (search-comment
              (org-fill-template
               org-babel-tangle-comment-format-beg
               `(("link" . ,org-id)
		 ("source-name" . ,source-name))))
             (file-path
              (expand-file-name
               (org-babel-effective-tangled-filename
		buffer lang tangled-file))))
	(if (file-exists-p file-path)
            (progn
              (find-file file-path)
              (goto-char (point-min))
              (search-forward search-comment)
              ;; Move to the first line of the tangled source.
              (forward-line 1)
              ;; Move to the corresponding source line.
              (forward-line source-line))
          (message
           "Tangled file does not exist. Run `org-babel-tangle` to generate it.")))
    (message "Not in an Org source block, cannot jump to tangled file.")))
;; b0f5ee4f-0a09-410e-b8f2-45e07803cfb6 ends here

;; [[file:lpe-ng.org::2a68f69f-a06f-4817-a3eb-309bbdca089d][2a68f69f-a06f-4817-a3eb-309bbdca089d]]
(defun lpe-ng-remove-all-results ()
  "Remove the results of all Org Babel source blocks of the current buffer."
  (interactive)
  (org-babel-map-src-blocks nil
    (org-babel-remove-result)))
;; 2a68f69f-a06f-4817-a3eb-309bbdca089d ends here

;; [[file:lpe-ng.org::4b2fc6f0-604f-424b-b368-04f13cd6ecaa][4b2fc6f0-604f-424b-b368-04f13cd6ecaa]]
(defun lpe-ng-regenerate-uuids ()
  "Regenerate the UUID names of the Org Babel source blocks of the buffer.
Results are removed first. Only names in UUID format are regenerated.
Print the number of regenerated names."
  (interactive)
  (unless (derived-mode-p 'org-mode)
    (user-error "This command works only in Org mode"))
  (lpe-ng-remove-all-results)
  (save-excursion
    (let ((ast (org-element-parse-buffer))
          (count 0))
      (org-element-map ast 'src-block
        (lambda (src)
          (let ((name (org-element-property :name src)))
            (when (and name
                       (string-match-p
                        "\\`[[:xdigit:]]\\{8\\}-[[:xdigit:]]\\{4\\}-[[:xdigit:]]\\{4\\}-[[:xdigit:]]\\{4\\}-[[:xdigit:]]\\{12\\}\\'"
                        name))
              (goto-char (org-element-property :begin src))
              (when (re-search-forward
                     "^[[:space:]]*#\\+name:[[:space:]]+"
                     (org-element-property :end src) t)
                (let ((uuid-start (point))
                      (uuid-end (line-end-position)))
                  (delete-region uuid-start uuid-end)
                  (insert (org-id-uuid))
                  (cl-incf count)))))))
      (message "lpe-ng: regenerated %d UUID(s)" count))))
;; 4b2fc6f0-604f-424b-b368-04f13cd6ecaa ends here

;; [[file:lpe-ng.org::ab68aa8c-35b7-4418-a95e-b1f5c7c53abb][ab68aa8c-35b7-4418-a95e-b1f5c7c53abb]]
(defun lpe-ng-ensure-src-block-names ()
  "Ensure that all Org Babel source blocks of the buffer have a name.
A block without a name gets a \"#+name: <uuid>\" line inserted just above
it, where <uuid> is generated using `org-id-uuid'."
  (interactive)
  (unless (derived-mode-p 'org-mode)
    (user-error "This command works only in Org mode"))
  (save-excursion
    (let ((ast (org-element-parse-buffer)))
      ;; Iterate backwards so that insertions do not shift the
      ;; positions of the blocks still to be processed.
      (dolist (src (reverse (org-element-map ast 'src-block #'identity)))
        (unless (org-element-property :name src)
          (goto-char (org-element-property :begin src))
          (insert (format "#+name: %s\n" (org-id-uuid))))))))
;; ab68aa8c-35b7-4418-a95e-b1f5c7c53abb ends here

;; [[file:lpe-ng.org::83358da7-f6f2-447c-9151-09ae47004e0b][83358da7-f6f2-447c-9151-09ae47004e0b]]
(defun lpe-ng--git-mv (old-file new-file)
  "Rename OLD-FILE to NEW-FILE with \"git mv\", then stage NEW-FILE.
Staging NEW-FILE records its current content, so that the changes saved
before the rename are in the index too.  Run from the directory of
OLD-FILE.  Signal a `user-error' if Git fails, for example if OLD-FILE
is not tracked."
  (let ((default-directory (file-name-directory old-file)))
    (with-temp-buffer
      (unless (and (zerop (call-process "git" nil t nil "mv" old-file new-file))
                   (zerop (call-process "git" nil t nil "add" new-file)))
        (user-error "git mv or git add failed: %s" (string-trim (buffer-string)))))))

(defun lpe-ng-rename-file-from-title (&optional git-mv)
  "Rename the current Org file and buffer using its #+title.
Runs of characters that are neither alphanumeric, nor \"_\" nor \"-\" are
replaced by \"_\" in the title, and the extension of the file is kept.
With prefix argument GIT-MV, rename the file with \"git mv\"."
  (interactive "P")
  (unless (derived-mode-p 'org-mode)
    (user-error "This command works only in Org mode"))
  (let* ((old-file (buffer-file-name))
         (title (org-get-title))
         (extension (and old-file (file-name-extension old-file)))
         (directory (and old-file (file-name-directory old-file))))
    (unless old-file
      (user-error "Buffer is not visiting a file"))
    (unless (and title (not (string-empty-p title)))
      (user-error "No #+title found"))
    (let* ((slug (string-trim
                  (replace-regexp-in-string
                   "[^[:alnum:]_-]+" "_"
                   (ucs-normalize-NFC-string title))))
           (slug (replace-regexp-in-string "_+" "_" slug))
           (slug (string-trim slug "_+" "_+"))
           (new-name (if extension (concat slug "." extension) slug))
           (new-file (expand-file-name new-name directory)))
      (when (file-exists-p new-file)
        (user-error "Destination already exists: %s" new-file))
      (save-buffer)
      (if git-mv
          (lpe-ng--git-mv old-file new-file)
        (rename-file old-file new-file))
      (set-visited-file-name new-file t t)
      (message "Renamed to %s" new-name))))
;; 83358da7-f6f2-447c-9151-09ae47004e0b ends here

;; [[file:lpe-ng.org::f36c8c1a-8ed9-497e-8c72-f41a644fdf2f][f36c8c1a-8ed9-497e-8c72-f41a644fdf2f]]
(defun lpe-ng-copy-full-path ()
  "Copy the full path of the file visited by the current buffer to the kill ring.
The path is absolute, as returned by `expand-file-name'. Signal a
`user-error' if the buffer is not visiting a file."
  (interactive)
  (let ((file (expand-file-name
               (or (buffer-file-name)
                   (user-error "Buffer is not visiting a file")))))
    (kill-new file)
    (message "Copied %s" file)))
;; f36c8c1a-8ed9-497e-8c72-f41a644fdf2f ends here

;; [[file:lpe-ng.org::375fe478-c62b-4945-9b36-1d78d9a50e8a][375fe478-c62b-4945-9b36-1d78d9a50e8a]]
(defun lpe-ng-delete-visited-file (&optional buffer)
  "Move the file visited by BUFFER to the trash, and kill BUFFER.
BUFFER defaults to the current buffer. Ask for confirmation first. Signal a
`user-error' if BUFFER is not visiting a file."
  (interactive)
  (let* ((buffer (or buffer (current-buffer)))
         (file (expand-file-name
                (or (buffer-file-name buffer)
                    (user-error "Buffer %s is not visiting a file"
                                (buffer-name buffer))))))
    (when (and (y-or-n-p (format "Move %s to the trash? " file))
               (kill-buffer buffer))
      (move-file-to-trash file)
      (message "Moved %s to the trash" file))))
;; 375fe478-c62b-4945-9b36-1d78d9a50e8a ends here

;; [[file:lpe-ng.org::8ad4bf8a-8c86-47a7-8542-2334c42f5714][8ad4bf8a-8c86-47a7-8542-2334c42f5714]]
(defun lpe-ng--publish-initialize ()
  "Initialize Org Publish projects for the lpe-ng project in `default-directory'."
  (let ((project-name (lpe-ng-project-name))
        (project-root (lpe-ng-project-root)))
    (unless project-root
      (user-error "Cannot determine the current lpe-ng project"))
    (let* ((org-project  (concat project-name "-org"))
           (data-project (concat project-name "-data"))
           (home-url     (or lpe-ng-publish-home-url
                             (concat "file://" (expand-file-name "index.html" (lpe-ng-publish-dir)))))
           (exclude      (mapconcat
			  (lambda (dir)
			    (concat "\\`" (regexp-quote (file-name-as-directory dir)) ".*"))
			  (cons lpe-ng-publish-dir lpe-ng-excluded-paths)
			  "\\|"))
 	   (head-extra   (concat
 			  "<link rel=\"stylesheet\" type=\"text/css\" "
 			  "href=\"https://orgmode.org/worg/style/worg.css\" />\n"
 			  "<style>#content { max-width: none !important; "
 			  "width: 65% !important; margin: 0 auto !important; }</style>"))
 	   (projects
 	    `((,org-project
 	       :base-directory ,project-root
 	       :base-extension "org"
 	       :exclude ,exclude
 	       :recursive t
 	       :publishing-directory ,(lpe-ng-publish-dir)
 	       :publishing-function org-html-publish-to-html
 	       ;; sitemap
 	       :auto-sitemap t
 	       :sitemap-filename "index.org"
 	       :sitemap-title ,project-name
 	       :sitemap-sort-files alphabetically
 	       ;; html
 	       :html-head-include-default-style nil
 	       :html-head-extra ,head-extra
 	       :html-link-home ,home-url
 	       :html-link-up ,home-url
 	       ;; Anchor headlines with ID as "ID-<uuid>", the fragment used
 	       ;; by ox-html for `id:' links to another file
 	       :html-prefer-user-labels t
 	       :html-use-infojs t
 	       :html-infojs-options ((path . "https://orgmode.org/org-info.js")
 				     (view . "all") (toc . :with-toc)
 				     (ftoc . "0") (tdepth . "max") (sdepth . "max")
 				     (mouse . "underline") (buttons . "0") (ltoc . "1")
 				     (up . :html-link-up) (home . :html-link-home))
 	       ;; content
 	       :headline-levels 6
 	       :section-numbers t
 	       :with-toc 2
	     :with-sub-superscript {}
 	       :with-tags not-in-toc
 	       :babel-evaluate nil)
 	      (,data-project
 	       :base-directory ,project-root
 	       :base-extension "nb\\|[ch]pp\\|png\\|svg\\|eps\\|pdf"
 	       :exclude ,exclude
 	       :recursive t
 	       :publishing-directory ,(lpe-ng-publish-dir)
 	       :publishing-function org-publish-attachment)
 	      (,project-name
 	       :components (,org-project ,data-project)))))
      ;; Replace only our own entries, keep the user's other projects
      (dolist (p projects)
        (setq org-publish-project-alist
	      (assoc-delete-all (car p) org-publish-project-alist)))
      (setq org-publish-project-alist
 	    (append projects org-publish-project-alist))
      (message "Org Publish initialized for %s (%s)" project-name project-root)
      project-name)))
;; 8ad4bf8a-8c86-47a7-8542-2334c42f5714 ends here

;; [[file:lpe-ng.org::e005795e-9372-4be4-a9a5-2a0444b8a316][e005795e-9372-4be4-a9a5-2a0444b8a316]]
(defun lpe-ng--publish-release-sitemap-buffer (sitemap-file)
  "Kill the buffer visiting SITEMAP-FILE, if any.
Org Publish writes the sitemap to disk, then exports it from the buffer
visiting it when there is one: that buffer still holds the previous
sitemap, and the published page would be out of date.  Signal a
`user-error' if the buffer has unsaved changes, since publishing
overwrites its file."
  (let ((buffer (find-buffer-visiting sitemap-file)))
    (when buffer
      (when (buffer-modified-p buffer)
        (user-error "Save or revert %s before publishing: it is regenerated"
                    sitemap-file))
      (kill-buffer buffer))))
;; e005795e-9372-4be4-a9a5-2a0444b8a316 ends here

;; [[file:lpe-ng.org::7626dfd2-381e-4ab5-a2c7-66bba6f33ab2][7626dfd2-381e-4ab5-a2c7-66bba6f33ab2]]
(defun lpe-ng--publish-remove-project-cache (project-name)
  "Remove the Org Publish cache files of the project PROJECT-NAME.
Delete the files of its components PROJECT-NAME-org and
PROJECT-NAME-data in `org-publish-timestamp-directory', and empty the
cache in memory, which would otherwise be written back.  The cache
files of the other projects are kept."
  (dolist (component (list (concat project-name "-org")
                           (concat project-name "-data")))
    (let ((cache-file (expand-file-name (concat component ".cache")
                                        org-publish-timestamp-directory)))
      (when (file-exists-p cache-file)
        (delete-file cache-file))))
  (org-publish-reset-cache))
;; 7626dfd2-381e-4ab5-a2c7-66bba6f33ab2 ends here

;; [[file:lpe-ng.org::e2d7f584-e0b7-405c-b2ed-f08b300f9080][e2d7f584-e0b7-405c-b2ed-f08b300f9080]]
(defun lpe-ng-publish-project (&optional force)
  "Publish the current lpe-ng project.
With prefix argument FORCE, republish everything, ignoring the
publish cache and timestamps, after removing the cache files of the
project (see `lpe-ng--publish-remove-project-cache'): titles stored
in the cache are then read again from the files.
The Org files of the project are added to `org-id-extra-files' while
publishing, so that the id: links between them are resolved. Org's
variables are restored afterwards; only its ID database, saved when
Org rescans the files, keeps the IDs of the project.
The buffer visiting the sitemap index.org, if any, is killed first,
so that the regenerated sitemap is exported (see
`lpe-ng--publish-release-sitemap-buffer')."
  (interactive "P")
  (let ((org-publish-project-alist org-publish-project-alist)
        (org-publish-use-timestamps-flag org-publish-use-timestamps-flag)
        (org-html-use-infojs org-html-use-infojs)
        (org-html-infojs-options org-html-infojs-options)
        (org-export-use-babel org-export-use-babel)
        (org-cite-global-bibliography
         (if lpe-ng-bibliography-file
             (list (expand-file-name lpe-ng-bibliography-file))
           org-cite-global-bibliography))
        ;; The project's Org files, then the user's own extra files.
        ;; `org-id-extra-files' may be a symbol naming the list, by
        ;; default one of org-agenda, which may not be loaded.
        (org-id-extra-files
         (append (lpe-ng-files-ext-exclude-path "org")
                 (if (symbolp org-id-extra-files)
                     (and (boundp org-id-extra-files)
                          (symbol-value org-id-extra-files))
                   org-id-extra-files))))
    (let* ((project-name (lpe-ng--publish-initialize))
           (org-project (cdr (assoc (concat project-name "-org")
                                    org-publish-project-alist))))
      ;; Export the regenerated sitemap, not a stale buffer of it
      (lpe-ng--publish-release-sitemap-buffer
       (expand-file-name (plist-get org-project :sitemap-filename)
                         (plist-get org-project :base-directory)))
      (when force
        (lpe-ng--publish-remove-project-cache project-name))
      (message "Publishing %s%s..." project-name (if force " (forced)" ""))
      (org-publish project-name force)
      (message "Published %s" project-name))))
;; e2d7f584-e0b7-405c-b2ed-f08b300f9080 ends here

;; [[file:lpe-ng.org::6d1f28bb-a9a5-4238-bf99-33718e3fa34a][6d1f28bb-a9a5-4238-bf99-33718e3fa34a]]
(defun lpe-ng-browse-published-project ()
  "Open the index.html page of the published project in a browser."
  (interactive)
  (browse-url-of-file (expand-file-name "index.html" (lpe-ng-publish-dir))))
;; 6d1f28bb-a9a5-4238-bf99-33718e3fa34a ends here

;; [[file:lpe-ng.org::293838da-04c9-4c49-9dd6-618d7ae387c7][293838da-04c9-4c49-9dd6-618d7ae387c7]]
(add-to-list 'org-babel-tangle-lang-exts '("julia-vterm" . "jl"))
;; 293838da-04c9-4c49-9dd6-618d7ae387c7 ends here

;; [[file:lpe-ng.org::39d6b1a6-03a0-4b02-863d-4050f850b4e9][39d6b1a6-03a0-4b02-863d-4050f850b4e9]]
(defun lpe-ng--block-session (language)
  "Return the session of the LANGUAGE source block at point, as a string.
Return nil when point is not in such a block, or when the block names no
session. A Lisp :session is evaluated; the other header arguments of the
block, such as :var, are not."
  (let ((datum (org-element-context)))
    (when (and (memq (org-element-type datum) '(src-block inline-src-block))
               (<= (point)
                   (save-excursion
                     (goto-char (org-element-property :end datum))
                     (skip-chars-backward " \t\r\n")
                     (point))))
      (let ((info (org-babel-get-src-block-info t datum)))
        (when (equal (car info) language)
          (let* ((raw (cdr (assq :session (nth 2 info))))
                 (session (if (stringp raw) (org-babel-read raw) raw)))
            (unless (member session '(nil "none"))
              (format "%s" session))))))))

(defun lpe-ng--find-session-buffer (language session-buffer-name default-buffer-name)
  "Return the session buffer of LANGUAGE for the Org buffer at point, or nil.
The session is the one of the LANGUAGE block at point, if any, else the
:session of the header-args:LANGUAGE or header-args property of the
file. SESSION-BUFFER-NAME is a function from the session, a string, to
the name of its buffer. Without any :session, the buffer is named
DEFAULT-BUFFER-NAME. Return nil if the buffer does not exist."
  (when (derived-mode-p 'org-mode)
    (let ((session (or (lpe-ng--block-session language)
                       (lpe-ng--org-entry-get (concat "header-args:" language) :session)
                       (lpe-ng--org-entry-get "header-args" :session))))
      (get-buffer (if session
                      (funcall session-buffer-name (format "%s" session))
                    default-buffer-name)))))

(defun lpe-ng--popup-session-buffer (buffer label)
  "Display the session BUFFER, selecting its window unless a prefix argument is given.
LABEL names the kind of session in the message shown when BUFFER is nil."
  (cond
   ((null buffer)
    (message "No %s buffer" label))
   (current-prefix-arg
    (display-buffer buffer))
   (t
    (pop-to-buffer buffer))))

(defun lpe-ng--find-julia-vterm-buffer ()
  "Returns julia-vterm buffer for the session at point.
The session is the one of the julia-vterm block at point, if any, else
the :session of the file. If no :session found try with \"*julia:main*\".
If the buffer does not exist returns nil"
  (lpe-ng--find-session-buffer "julia-vterm"
                               (lambda (session) (concat "*julia:" session "*"))
                               "*julia:main*"))
;; 39d6b1a6-03a0-4b02-863d-4050f850b4e9 ends here

;; [[file:lpe-ng.org::517ab826-ffc0-4317-bd4c-61d205466d0b][517ab826-ffc0-4317-bd4c-61d205466d0b]]
(defun lpe-ng-popup-julia-vterm ()
  "Popup julia-vterm terminal.
  With a prefix argument, display the buffer but keep the current
  window selected."
  (interactive)
  (lpe-ng--popup-session-buffer (lpe-ng--find-julia-vterm-buffer) "julia-vterm"))
;; 517ab826-ffc0-4317-bd4c-61d205466d0b ends here

;; [[file:lpe-ng.org::b707b45b-477a-45a8-adfb-5f4bf012465b][b707b45b-477a-45a8-adfb-5f4bf012465b]]
(defun lpe-ng-kill-julia-vterm ()
  "Kill julia-vterm terminal."
 (interactive)
 (let ((julia-vterm-buffer (lpe-ng--find-julia-vterm-buffer)))
   (when julia-vterm-buffer
	(kill-buffer julia-vterm-buffer))))
;; b707b45b-477a-45a8-adfb-5f4bf012465b ends here

;; [[file:lpe-ng.org::cf93697b-fd94-49a4-a2d3-1fadf07ea6a2][cf93697b-fd94-49a4-a2d3-1fadf07ea6a2]]
(defun lpe-ng--find-R-buffer ()
  "Return the R (ESS) buffer for the session at point, or nil.
The session is the one of the R block at point, if any, else the
:session of the file, and the buffer is named like it. Without any
:session, the buffer is \"*R:main*\"."
  (lpe-ng--find-session-buffer "R" #'identity "*R:main*"))

(defun lpe-ng-popup-R ()
  "Popup the R session buffer.
With a prefix argument, display the buffer but keep the current
window selected."
  (interactive)
  (lpe-ng--popup-session-buffer (lpe-ng--find-R-buffer) "R"))

(defun lpe-ng-kill-R ()
  "Kill the R session buffer."
  (interactive)
  (let ((buffer (lpe-ng--find-R-buffer)))
    (when buffer
      (kill-buffer buffer))))
;; cf93697b-fd94-49a4-a2d3-1fadf07ea6a2 ends here

;; [[file:lpe-ng.org::6e8920a9-91d2-44d3-bd3f-cfb8b01f5abe][6e8920a9-91d2-44d3-bd3f-cfb8b01f5abe]]
(defun lpe-ng--python-session-buffer-name (session)
  "Return the name of the Python buffer of SESSION.
SESSION is used as is when it already starts and ends with an asterisk,
else the asterisks are added, as Org does."
  (if (string-match-p "\\`\\*.*\\*\\'" session)
      session
    (concat "*" session "*")))

(defun lpe-ng--find-python-buffer ()
  "Return the Python buffer for the session at point, or nil.
The session is the one of the python block at point, if any, else the
:session of the file. Without any :session, the buffer is
\"*Python:main*\"."
  (lpe-ng--find-session-buffer "python" #'lpe-ng--python-session-buffer-name
                               "*Python:main*"))

(defun lpe-ng-popup-python ()
  "Popup the Python session buffer.
With a prefix argument, display the buffer but keep the current
window selected."
  (interactive)
  (lpe-ng--popup-session-buffer (lpe-ng--find-python-buffer) "Python"))

(defun lpe-ng-kill-python ()
  "Kill the Python session buffer."
  (interactive)
  (let ((buffer (lpe-ng--find-python-buffer)))
    (when buffer
      (kill-buffer buffer))))
;; 6e8920a9-91d2-44d3-bd3f-cfb8b01f5abe ends here

;; [[file:lpe-ng.org::c9490726-64a5-40c9-9b17-5f6e0f3d6e04][c9490726-64a5-40c9-9b17-5f6e0f3d6e04]]
(dolist (entry '(("C_src" "c" c) ("C_header" "h" c)
                 ("C++_src" "cpp" c++) ("C++_header" "hpp" c++)))
  (add-to-list 'org-babel-tangle-lang-exts (cons (nth 0 entry) (nth 1 entry)))
  (add-to-list 'org-src-lang-modes (cons (nth 0 entry) (nth 2 entry))))
;; c9490726-64a5-40c9-9b17-5f6e0f3d6e04 ends here

;; [[file:lpe-ng.org::76ff29c7-7137-4b52-9633-128845ad0b55][76ff29c7-7137-4b52-9633-128845ad0b55]]
(declare-function org-babel-execute:C "ob-C" (body params))
(declare-function org-babel-execute:C++ "ob-C" (body params))

(defun org-babel-execute:C_src (body params)
  "Execute a C_src block (BODY, PARAMS) as a C block, with `ob-C'."
  (require 'ob-C)
  (org-babel-execute:C body params))

(defun org-babel-execute:C_header (body params)
  "Execute a C_header block (BODY, PARAMS) as a C block, with `ob-C'."
  (require 'ob-C)
  (org-babel-execute:C body params))

(defun org-babel-execute:C++_src (body params)
  "Execute a C++_src block (BODY, PARAMS) as a C++ block, with `ob-C'."
  (require 'ob-C)
  (org-babel-execute:C++ body params))

(defun org-babel-execute:C++_header (body params)
  "Execute a C++_header block (BODY, PARAMS) as a C++ block, with `ob-C'."
  (require 'ob-C)
  (org-babel-execute:C++ body params))
;; 76ff29c7-7137-4b52-9633-128845ad0b55 ends here

;; [[file:lpe-ng.org::8e4e64c2-6b47-4534-bcac-281fa15531e7][8e4e64c2-6b47-4534-bcac-281fa15531e7]]
(defun lpe-ng--require-org-roam ()
  "Load Org-roam or signal an error if it is unavailable."
  (unless (require 'org-roam nil t)
    (user-error "Org-roam is not available")))
;; 8e4e64c2-6b47-4534-bcac-281fa15531e7 ends here

;; [[file:lpe-ng.org::502b3f5f-7fc2-485c-a61c-2c73e1b71a26][502b3f5f-7fc2-485c-a61c-2c73e1b71a26]]
(declare-function org-roam-db-sync "org-roam")
;; 502b3f5f-7fc2-485c-a61c-2c73e1b71a26 ends here

;; [[file:lpe-ng.org::d7fcdf02-734a-4b48-97a3-2d9a58816834][d7fcdf02-734a-4b48-97a3-2d9a58816834]]
(defun lpe-ng-set-roam-dir-project-root ()
  "Configure Org-roam for the current project.

Set `org-roam-directory` to the current project root, obtained from
`lpe-ng-project-root`, and set `org-roam-db-location` to the
`.org-roam.db` file located in that directory.

Synchronize the Org-roam database with `org-roam-db-sync` when the
project root changes or when the database does not yet exist.

If the project root cannot be determined, signal a `user-error`.

When called interactively, display the configured Org-roam directory
and database location in the echo area.

Return the value of `org-roam-directory`."
  (interactive)
  (lpe-ng--require-org-roam)
  (let ((root-dir (lpe-ng-project-root)))
    (if (not root-dir)
        (user-error "Cannot determine the current project root")
      (let* ((roam-dir (file-name-as-directory root-dir))
             (db-location (f-join roam-dir ".org-roam.db"))
             (directory-changed-p
              (or (null org-roam-directory)
                  (not (equal (file-truename org-roam-directory)
                              (file-truename roam-dir)))))
             (db-exists-p (file-exists-p db-location)))

        ;; Configure Org-roam for the current project.
        (setq org-roam-directory roam-dir
              org-roam-db-location db-location)

        ;; Synchronize only when the project changed or the database
        ;; does not exist yet.
        (when (or directory-changed-p
                  (not db-exists-p))
          (org-roam-db-sync))

        (when (called-interactively-p 'interactive)
          (message "Org-roam: %s (database: %s)"
                   org-roam-directory
                   org-roam-db-location))

        org-roam-directory))))
;; d7fcdf02-734a-4b48-97a3-2d9a58816834 ends here

;; [[file:lpe-ng.org::e988f8ab-6314-4bcb-ab78-db74d3b13b0b][e988f8ab-6314-4bcb-ab78-db74d3b13b0b]]
(defconst lpe-ng--snippets-dir
  (expand-file-name "snippets"
                    (file-name-directory (or load-file-name buffer-file-name)))
  "Directory containing the bundled YASnippet snippets.")

;;;###autoload
(defun lpe-ng-load-snippets ()
  "Register and load the bundled YASnippet snippets."
  (interactive)
  (unless (file-directory-p lpe-ng--snippets-dir)
    (user-error "Missing snippets directory: %s" lpe-ng--snippets-dir))
  (add-to-list 'yas-snippet-dirs lpe-ng--snippets-dir t)
  (yas-load-directory lpe-ng--snippets-dir t))

(lpe-ng-load-snippets)
;; e988f8ab-6314-4bcb-ab78-db74d3b13b0b ends here

;; [[file:lpe-ng.org::ab243d7c-91f6-42ac-8e74-55b14104683e][ab243d7c-91f6-42ac-8e74-55b14104683e]]
(provide 'lpe-ng)
;; ab243d7c-91f6-42ac-8e74-55b14104683e ends here
