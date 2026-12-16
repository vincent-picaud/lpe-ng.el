;;; test.el --- Tests for lpe-ng -*- lexical-binding: t -*-

(add-to-list 'load-path
             (file-name-directory
              (directory-file-name
               (file-name-directory (or load-file-name buffer-file-name)))))

(require 'ert)
(require 'cl-lib)
(require 'f)
(require 'lpe-ng)

;; [[file:test.org::d11192fc-91ac-4323-b7c5-fc4ad1f28a32][d11192fc-91ac-4323-b7c5-fc4ad1f28a32]]
(defvar lpe-ng-test--counter 0
  "Counter bumped by mocks, to check what has been executed.")

(defun lpe-ng-test--kill-buffers-under (dir)
  "Kill the buffers visiting files below DIR, discarding their changes."
  (dolist (buf (buffer-list))
    (let ((file (buffer-file-name buf)))
      (when (and file (f-ancestor-of-p dir file))
        (with-current-buffer buf (set-buffer-modified-p nil))
        (kill-buffer buf)))))

(defmacro lpe-ng-test-with-project (root &rest body)
  "Run BODY with ROOT bound to a temporary project directory."
  (declare (indent 1))
  (let ((parent (make-symbol "parent")))
    `(let* ((,parent (make-temp-file "lpe-ng-test-" t))
            (,root (f-slash (f-join ,parent "myproject")))
            (default-directory ,root))
       (make-directory ,root)
       (unwind-protect
           (cl-letf (((symbol-function 'project-current)
                      (lambda (&rest _) (cons 'transient ,root)))
                     ((symbol-function 'project-root)
                      (lambda (_project) ,root)))
             ,@body)
         (lpe-ng-test--kill-buffers-under ,parent)
         (delete-directory ,parent t)))))

(defmacro lpe-ng-test-without-project (&rest body)
  "Run BODY as if the current buffer was not in a project."
  (declare (indent 0))
  `(cl-letf (((symbol-function 'project-current) (lambda (&rest _) nil)))
     ,@body))

(defmacro lpe-ng-test-with-org-buffer (content needle &rest body)
  "Run BODY in an Org buffer holding CONTENT, point just after NEEDLE."
  (declare (indent 2))
  `(with-temp-buffer
     (org-mode)
     (insert ,content)
     (goto-char (point-min))
     (search-forward ,needle)
     ,@body))

(defun lpe-ng-test--write (root relpath &optional content)
  "Create RELPATH under ROOT (with CONTENT) and return its absolute path."
  (let ((file (f-join root relpath)))
    (f-mkdir-full-path (f-parent file))
    (f-write-text (or content "") 'utf-8 file)
    file))

(defun lpe-ng-test--abs (root relpaths)
  "Return RELPATHS as absolute paths under ROOT."
  (mapcar (lambda (rel) (f-join root rel)) relpaths))

(defun lpe-ng-test--sorted (files)
  "Return a sorted copy of FILES, to compare lists without order."
  (sort (copy-sequence files) #'string<))

(defconst lpe-ng-test--julia-block
  (concat "* Heading\n"
          "#+name: my-block\n"
          "#+begin_src julia\n"
          "  println(1)\n"
          "#+end_src\n")
  "Org text with a named Julia block.")

(defconst lpe-ng-test--unnamed-block
  (concat "* Heading\n"
          "#+begin_src emacs-lisp\n"
          "  (+ 1 1)\n"
          "#+end_src\n")
  "Org text with an unnamed Emacs Lisp block.")

(defconst lpe-ng-test--test-block
  (concat "* Heading\n"
          "#+name: test\n"
          "#+begin_src emacs-lisp\n"
          "  (+ 1 1)\n"
          "#+end_src\n")
  "Org text with a block named \"test\".")
;; d11192fc-91ac-4323-b7c5-fc4ad1f28a32 ends here

;; [[file:test.org::971ca65e-b9fd-4b04-8919-10c619d3f0c3][971ca65e-b9fd-4b04-8919-10c619d3f0c3]]
(ert-deftest test-lpe-ng--exclude-path ()
  "Files below excluded directories are removed."
  (lpe-ng-test-with-project root
    (let ((all '("README.org" "lpe-ng.org" "test/test.org" "data/d.org")))
      (dolist (file all) (lpe-ng-test--write root file))
      (dolist (case '((("test")        "README.org" "lpe-ng.org" "data/d.org")
                      (("test" "data") "README.org" "lpe-ng.org")
                      (nil             "README.org" "lpe-ng.org" "test/test.org" "data/d.org")))
        (should (equal (lpe-ng-test--sorted
                        (lpe-ng--exclude-path (lpe-ng-test--abs root all) (car case)))
                       (lpe-ng-test--sorted
                        (lpe-ng-test--abs root (cdr case))))))
      ;; relative paths do not depend on default-directory
      (let ((default-directory (f-join root "data")))
        (should (equal (lpe-ng-test--sorted
                        (lpe-ng--exclude-path (lpe-ng-test--abs root all) '("test")))
                       (lpe-ng-test--sorted
                        (lpe-ng-test--abs root '("README.org" "lpe-ng.org" "data/d.org")))))))))
;; 971ca65e-b9fd-4b04-8919-10c619d3f0c3 ends here

;; [[file:test.org::0ad9a0e4-c16f-47bc-9ed4-f5f8a9ae1e0e][0ad9a0e4-c16f-47bc-9ed4-f5f8a9ae1e0e]]
(ert-deftest test-lpe-ng--normalize-path ()
  "Paths become absolute; missing files and files outside the project are dropped."
  (let ((outside (make-temp-file "lpe-ng-outside-")))
    (unwind-protect
        (lpe-ng-test-with-project root
          (lpe-ng-test--write root "lpe-ng.org")
          (lpe-ng-test--write root "test/test.org")
          (should (equal (lpe-ng--normalize-path
                          (list "lpe-ng.org"
                                (f-join root "test" "test.org")
                                (f-join root "does_not_exist.org")
                                outside))
                         (lpe-ng-test--abs root '("lpe-ng.org" "test/test.org"))))
          ;; relative paths are resolved from the project root
          (let ((default-directory (f-join root "test")))
            (should (equal (lpe-ng--normalize-path (list "lpe-ng.org"))
                           (list (f-join root "lpe-ng.org"))))))
      (delete-file outside))
    (lpe-ng-test-without-project
      (should-not (lpe-ng--normalize-path (list "some/file.txt"))))))
;; 0ad9a0e4-c16f-47bc-9ed4-f5f8a9ae1e0e ends here

;; [[file:test.org::7dd5a8d4-e396-45c7-8abe-4ab23a1a7428][7dd5a8d4-e396-45c7-8abe-4ab23a1a7428]]
(ert-deftest test-lpe-ng--babel-block-accessors ()
  "Language, extension and name of the block at point."
  (let ((org-babel-tangle-lang-exts '(("julia" . "jl") ("emacs-lisp" . "el"))))
    (lpe-ng-test-with-org-buffer lpe-ng-test--julia-block "println"
      (should (equal (lpe-ng--get-babel-block-lang) "julia"))
      (should (equal (lpe-ng--get-babel-block-lang-ext) "jl"))
      (should (equal (lpe-ng--get-babel-block-name) "my-block"))
      ;; Outside any block there is nothing.
      (goto-char (point-min))
      (should-not (lpe-ng--get-babel-block-lang))
      (should-not (lpe-ng--get-babel-block-name)))
    (lpe-ng-test-with-org-buffer lpe-ng-test--unnamed-block "(+ 1 1)"
      (should-not (lpe-ng--get-babel-block-name)))))
;; 7dd5a8d4-e396-45c7-8abe-4ab23a1a7428 ends here

;; [[file:test.org::592e6e57-53c7-4d13-b510-62602302aae3][592e6e57-53c7-4d13-b510-62602302aae3]]
(ert-deftest test-lpe-ng--get-language-ext ()
  "Extension lookup from a string or a symbol."
  (let ((org-babel-tangle-lang-exts '(("C" . "c") ("julia" . "jl"))))
    (should (equal (lpe-ng--get-language-ext-lang-from-string "C") "c"))
    (should (equal (lpe-ng--get-language-ext-lang-from-symbol 'julia) "jl"))
    (should-not (lpe-ng--get-language-ext-lang-from-string "unknown"))))

(ert-deftest test-lpe-ng-julia-vterm-extension ()
  "The package registers the .jl extension for julia-vterm blocks."
  (should (equal (lpe-ng--get-language-ext-lang-from-string "julia-vterm") "jl")))
;; 592e6e57-53c7-4d13-b510-62602302aae3 ends here

;; [[file:test.org::9d5e4cc5-699d-4abb-a628-ef64bc9d88be][9d5e4cc5-699d-4abb-a628-ef64bc9d88be]]
(ert-deftest test-lpe-ng-c-cpp-languages ()
  "C_src, C_header, C++_src and C++_header are tangled, edited and executed."
  (pcase-dolist (`(,lang ,ext ,mode) '(("C_src" "c" c-mode) ("C_header" "h" c-mode)
                                       ("C++_src" "cpp" c++-mode) ("C++_header" "hpp" c++-mode)))
    (should (equal (lpe-ng--get-language-ext-lang-from-string lang) ext))
    (should (eq (org-src-get-lang-mode lang) mode)))
  (require 'ob-C)
  (cl-letf (((symbol-function 'org-babel-execute:C)
             (lambda (body params) (list 'C body params)))
            ((symbol-function 'org-babel-execute:C++)
             (lambda (body params) (list 'C++ body params))))
    (should (equal (org-babel-execute:C_src "b" '((:x . 1))) '(C "b" ((:x . 1)))))
    (should (equal (org-babel-execute:C_header "b" nil) '(C "b" nil)))
    (should (equal (org-babel-execute:C++_src "b" nil) '(C++ "b" nil)))
    (should (equal (org-babel-execute:C++_header "b" nil) '(C++ "b" nil)))))
;; 9d5e4cc5-699d-4abb-a628-ef64bc9d88be ends here

;; [[file:test.org::d34ccf2b-5aa2-4425-8df0-b57d260a279e][d34ccf2b-5aa2-4425-8df0-b57d260a279e]]
(ert-deftest test-lpe-ng--org-entry-get ()
  "Properties are inherited; header arguments can be extracted."
  (with-temp-buffer
    (org-mode)
    (insert (concat "* Parent\n"
                    ":PROPERTIES:\n"
                    ":ID: c9b3ad91\n"
                    ":header-args:emacs-lisp: :results silent :exports code\n"
                    ":END:\n"
                    "** Child\n"))
    (should (equal (lpe-ng--org-entry-get "ID") "c9b3ad91"))
    (should-not (lpe-ng--org-entry-get "missing"))
    (should (equal (lpe-ng--org-entry-get "header-args:emacs-lisp" :exports)
                   "code"))))
;; d34ccf2b-5aa2-4425-8df0-b57d260a279e ends here

;; [[file:test.org::16207f98-db8f-4a61-acb8-bee6f9bbcab1][16207f98-db8f-4a61-acb8-bee6f9bbcab1]]
(ert-deftest test-lpe-ng-project-root-and-name ()
  "Root and name of the project, nil outside a project."
  (lpe-ng-test-with-project root
    (should (f-same-p (lpe-ng-project-root) root))
    (should (equal (lpe-ng-project-name) "myproject")))
  (lpe-ng-test-without-project
    (should-not (lpe-ng-project-root))
    (should-not (lpe-ng-project-name))))

(ert-deftest test-lpe-ng-dir-functions ()
  "Default directories are located below the project root."
  (lpe-ng-test-with-project root
    (dolist (spec '((lpe-ng-generated-dir . "generated")
                    (lpe-ng-test-dir . "test")
                    (lpe-ng-data-dir . "data")
                    (lpe-ng-publish-dir . "doc")
                    (lpe-ng-sandbox-dir . "sandbox")))
      (should (equal (f-relative (funcall (car spec)) root) (cdr spec))))))
;; 16207f98-db8f-4a61-acb8-bee6f9bbcab1 ends here

;; [[file:test.org::3b3e0f20-e898-48a1-b0c2-2aea17ef24db][3b3e0f20-e898-48a1-b0c2-2aea17ef24db]]
(ert-deftest test-lpe-ng-tangle-filenames ()
  "Tangle filenames, next to the buffer or in test/."
  (lpe-ng-test-with-project root
    (dolist (ext '("el" "jl" "c"))
      (let ((name (concat "myfile." ext)))
        (should (equal (lpe-ng--src-block-create-filename-with-ext "myfile" ext)
                       name))
        (should (equal (lpe-ng-tangle-here "myfile" ext) name))
        (should (equal (f-relative (lpe-ng-tangle-to-test "myfile" ext) root)
                       (f-join "test" name)))))))

(ert-deftest test-lpe-ng--subdir-mirror-path ()
  "project/XXX/file becomes project/DEST/XXX/file."
  (lpe-ng-test-with-project root
    (dolist (case '(("src/example.el" . "test/src/example.el")
                    ("file.el" . "test/file.el")))
      (should (equal (f-relative
                      (lpe-ng--subdir-mirror-path (lpe-ng-test-dir)
                                                  (f-join root (car case)))
                      root)
                     (cdr case))))))

(ert-deftest test-lpe-ng-to-generated ()
  "Generated files mirror the Org file location; the block needs a name."
  (lpe-ng-test-with-project root
    (lpe-ng-test-with-org-buffer lpe-ng-test--julia-block "println"
      (let ((buffer-file-name (f-join root "test" "example.org")))
        (should (equal (f-relative (lpe-ng-to-generated "png") root)
                       "generated/test/example--my-block.png"))
        ;; the target directory is created
        (should (f-dir-p (f-join root "generated" "test")))))
    (lpe-ng-test-with-org-buffer lpe-ng-test--unnamed-block "(+ 1 1)"
      (let ((buffer-file-name (f-join root "example.org")))
        (should-error (lpe-ng-to-generated "png"))))))
;; 3b3e0f20-e898-48a1-b0c2-2aea17ef24db ends here

;; [[file:test.org::c80cc67a-5525-41aa-bcc5-965f5fbb4a12][c80cc67a-5525-41aa-bcc5-965f5fbb4a12]]
(ert-deftest test-lpe-ng--get-babel-block-name-err-linting ()
  "Without a name: an error, or the placeholder while linting."
  (lpe-ng-test-with-org-buffer lpe-ng-test--unnamed-block "(+ 1 1)"
    (should-error (lpe-ng--get-babel-block-name-err))
    (let ((lpe-ng--linting t))
      (should (equal (lpe-ng--get-babel-block-name-err)
                     lpe-ng--linting-block-name))))
  (lpe-ng-test-with-org-buffer lpe-ng-test--julia-block "println"
    (let ((lpe-ng--linting t))
      (should (equal (lpe-ng--get-babel-block-name-err) "my-block")))))

(ert-deftest test-lpe-ng--org-lint-advice ()
  "The advice of `org-lint' is installed and binds `lpe-ng--linting'."
  (should (advice-member-p #'lpe-ng--org-lint-advice 'org-lint))
  (let (seen)
    (lpe-ng--org-lint-advice (lambda () (setq seen lpe-ng--linting)))
    (should (eq seen t)))
  (should-not lpe-ng--linting))

(ert-deftest test-lpe-ng-org-lint-generated-header ()
  "`org-lint' does not fail on a header calling `lpe-ng-to-generated-rel'."
  (require 'org-lint)
  (lpe-ng-test-with-project root
    (lpe-ng-test-with-org-buffer
        (concat "#+title: Example\n\n"
                "#+name: my-figure\n"
                "#+begin_src emacs-lisp :file (lpe-ng-to-generated-rel \"png\")\n"
                "  (+ 1 1)\n"
                "#+end_src\n")
        "#+title"
      (let ((buffer-file-name (f-join root "example.org")))
        (should (listp (org-lint '(wrong-header-argument))))))))
;; c80cc67a-5525-41aa-bcc5-965f5fbb4a12 ends here

;; [[file:test.org::f772f118-7f7d-4c6d-91f1-6528e56a7744][f772f118-7f7d-4c6d-91f1-6528e56a7744]]
(defun lpe-ng-test--latex-label-reports (content)
  "Return the messages of the checker `lpe-ng-latex-labels' on CONTENT."
  (require 'org-lint)
  (with-temp-buffer
    (org-mode)
    (insert content)
    (mapcar (lambda (report) (aref (nth 1 report) 2))
            (org-lint '(lpe-ng-latex-labels)))))

(ert-deftest test-lpe-ng-org-lint-latex-labels-registered ()
  "The checker is registered by the advice of `org-lint'."
  (require 'org-lint)
  (with-temp-buffer
    (org-mode)
    (org-lint))
  (should (seq-find (lambda (checker)
                      (eq (org-lint-checker-name checker)
                          'lpe-ng-latex-labels))
                    org-lint--checkers)))

(ert-deftest test-lpe-ng-org-lint-latex-labels-clean ()
  "No report when every reference has its label."
  (should-not
   (lpe-ng-test--latex-label-reports
    (concat "\\begin{equation}\\label{eq:a}\n  x = 1\n\\end{equation}\n\n"
            "\\begin{equation}\\label{eq:b}\n  y = 2\n\\end{equation}\n\n"
            "See \\ref{eq:a} and \\eqref{eq:b}.\n"))))

(ert-deftest test-lpe-ng-org-lint-latex-labels-missing ()
  "A \\ref or an \\eqref without \\label is reported."
  (should (equal (lpe-ng-test--latex-label-reports
                  (concat "\\begin{equation}\\label{eq:a}\n  x = 1\n\\end{equation}\n\n"
                          "See \\ref{eq:b} and \\eqref{eq:c}.\n"))
                 '("No \\label{eq:b} for this reference"
                   "No \\label{eq:c} for this reference"))))

(ert-deftest test-lpe-ng-org-lint-latex-labels-in-environment ()
  "A \\ref inside a LaTeX environment is checked too."
  (should (equal (lpe-ng-test--latex-label-reports
                  "\\begin{equation}\n  x = 1 \\quad \\text{by } \\eqref{eq:z}\n\\end{equation}\n")
                 '("No \\label{eq:z} for this reference"))))

(ert-deftest test-lpe-ng-org-lint-latex-labels-duplicate ()
  "A \\label already used is reported once, at its second occurrence."
  (should (equal (lpe-ng-test--latex-label-reports
                  (concat "\\begin{equation}\\label{eq:a}\n  x = 1\n\\end{equation}\n\n"
                          "\\begin{equation}\\label{eq:a}\n  y = 2\n\\end{equation}\n"))
                 '("Duplicate \\label{eq:a}"))))

(ert-deftest test-lpe-ng-org-lint-latex-labels-ignored ()
  "A \\ref in a source block or in verbatim text is ignored."
  (should-not
   (lpe-ng-test--latex-label-reports
    (concat "#+begin_src markdown\n  See \\ref{eq:none}.\n#+end_src\n\n"
            "#+begin_example\n  \\ref{eq:none}\n#+end_example\n\n"
            "Written =\\ref{eq:none}= or ~\\eqref{eq:none}~.\n"))))
;; f772f118-7f7d-4c6d-91f1-6528e56a7744 ends here

;; [[file:test.org::3d97c8d5-459c-40c9-b7a6-893f8174d5cb][3d97c8d5-459c-40c9-b7a6-893f8174d5cb]]
(ert-deftest test-lpe-ng-files-ext ()
  "Collect project files by extension, with and without exclusions."
  (lpe-ng-test-with-project root
    (dolist (file '("a.org" "sub/b.org" ".hidden/c.org" "lpe-setup/d.org" "tmp/e.org" "notes.txt"))
      (lpe-ng-test--write root file))
    (cl-flet ((org-files (&rest args)
                (lpe-ng-test--sorted (apply #'lpe-ng-files-ext-exclude-path args)))
              (abs (&rest rels)
                (lpe-ng-test--sorted (lpe-ng-test--abs root rels))))
      ;; no exclusion, hidden files are still ignored
      (should (equal (lpe-ng-test--sorted (lpe-ng-files-ext "org"))
                     (abs "a.org" "sub/b.org" "lpe-setup/d.org" "tmp/e.org")))
      ;; default exclusions (and default extension): lpe-setup and tmp
      (should (equal (org-files "org") (abs "a.org" "sub/b.org")))
      (should (equal (org-files) (org-files "org")))
      ;; explicit exclusions replace the default ones
      (should (equal (org-files "org" '("sub")) (abs "a.org" "lpe-setup/d.org" "tmp/e.org")))
      ;; nil falls back to the default exclusions
      (should (equal (org-files "org" nil) (org-files "org"))))))
;; 3d97c8d5-459c-40c9-b7a6-893f8174d5cb ends here

;; [[file:test.org::7f0c2f6e-3b0e-4a57-9d52-5d1b6a0e4c11][7f0c2f6e-3b0e-4a57-9d52-5d1b6a0e4c11]]
(ert-deftest test-lpe-ng-files-ext-below-hidden-directory ()
  "Only directories hidden *inside* the project hide files."
  (let* ((parent (make-temp-file "lpe-ng-test-" t))
         (root (f-slash (f-join parent ".hidden" "myproject"))))
    (unwind-protect
        (let ((default-directory root))
          (lpe-ng-test--write root "a.org")
          (lpe-ng-test--write root ".git/b.org")
          (cl-letf (((symbol-function 'project-current)
                     (lambda (&rest _) (cons 'transient root)))
                    ((symbol-function 'project-root) (lambda (_project) root)))
            (should (equal (lpe-ng-files-ext "org")
                           (list (f-join root "a.org"))))))
      (delete-directory parent t))))
;; 7f0c2f6e-3b0e-4a57-9d52-5d1b6a0e4c11 ends here

;; [[file:test.org::9fbf880b-e8e9-4cf9-a47e-c3e3fdb1cb45][9fbf880b-e8e9-4cf9-a47e-c3e3fdb1cb45]]
(ert-deftest test-lpe-ng-org-check-duplicate-block-names ()
  "Duplicates are found inside one file and across files."
  (lpe-ng-test-with-project root
    (let ((block (lambda (name) (format "#+name: %s\n#+begin_src emacs-lisp\n  1\n#+end_src\n\n" name))))
      (lpe-ng-test--write root "a.org"
                          (concat (funcall block "same-file") (funcall block "unique")
                                  (funcall block "same-file") (funcall block "two-files")))
      ;; the named table is not a block: its name is ignored, although
      ;; a block (named "two-files") comes after it
      (lpe-ng-test--write root "b.org"
                          (concat "#+name: unique\n| 1 |\n\n"
                                  "#+NAME: two-files\n#+header: :results silent\n"
                                  "#+BEGIN_SRC emacs-lisp\n  2\n#+END_SRC\n"))
      (lpe-ng-test--write root "tmp/c.org" (funcall block "unique"))
      (let ((a (f-join root "a.org"))
            (b (f-join root "b.org")))
        (should (equal (lpe-ng-org-check-duplicate-block-names)
                       (list (list "same-file" a a)
                             (list "two-files" a b))))))))

(ert-deftest test-lpe-ng-org-check-duplicate-block-names-none ()
  "Without duplicate, the result is nil."
  (lpe-ng-test-with-project root
    (lpe-ng-test--write root "a.org" "#+name: x\n#+begin_src emacs-lisp\n  1\n#+end_src\n")
    (lpe-ng-test--write root "b.org" "#+name: y\n#+begin_src emacs-lisp\n  2\n#+end_src\n")
    (should-not (lpe-ng-org-check-duplicate-block-names))))
;; 9fbf880b-e8e9-4cf9-a47e-c3e3fdb1cb45 ends here

;; [[file:test.org::e66b6207-7998-4f14-9155-9e7f451ac5b2][e66b6207-7998-4f14-9155-9e7f451ac5b2]]
(ert-deftest test-lpe-ng-create-DIR-property ()
  "A directory named after the file is created and set as DIR property."
  (lpe-ng-test-with-project root
    (with-temp-buffer
      (org-mode)
      (insert "* Test\n")
      (let ((buffer-file-name (f-join root "page.org")))
        (lpe-ng-create-DIR-property))
      (goto-char (point-min))
      (should (re-search-forward "^:DIR: +page$" nil t))
      (should (f-dir-p (f-join root "page"))))))
;; e66b6207-7998-4f14-9155-9e7f451ac5b2 ends here

;; [[file:test.org::8004380f-376b-4ba6-8103-4478f1a11dac][8004380f-376b-4ba6-8103-4478f1a11dac]]
(ert-deftest test-lpe-ng-rename-file-from-title ()
  "The file and its buffer are renamed after the title, the extension is kept."
  (lpe-ng-test-with-project root
    (let* ((file (lpe-ng-test--write root "draft.org"
                                     "#+title: My Page: Part 1 (draft)\n* Test\n"))
           (new-file (f-join root "My_Page_Part_1_draft.org"))
           (buf (find-file-noselect file)))
      (with-current-buffer buf
        (lpe-ng-rename-file-from-title))
      (should-not (f-exists-p file))
      (should (f-exists-p new-file))
      (should (equal (buffer-file-name buf) new-file)))))

(ert-deftest test-lpe-ng-rename-file-from-title-errors ()
  "Renaming fails outside Org mode, without a title, or onto an existing file."
  (lpe-ng-test-with-project root
    (let ((no-title (lpe-ng-test--write root "a.org" "* No title\n"))
          (taken (lpe-ng-test--write root "b.org" "#+title: Taken\n")))
      (lpe-ng-test--write root "Taken.org" "")
      (with-current-buffer (find-file-noselect no-title)
        (should-error (lpe-ng-rename-file-from-title) :type 'user-error))
      (with-current-buffer (find-file-noselect taken)
        (should-error (lpe-ng-rename-file-from-title) :type 'user-error))
      (with-temp-buffer
        (emacs-lisp-mode)
        (should-error (lpe-ng-rename-file-from-title) :type 'user-error))
      (should (f-exists-p no-title))
      (should (f-exists-p taken)))))
;; 8004380f-376b-4ba6-8103-4478f1a11dac ends here

;; [[file:test.org::b70508a2-91a4-4836-bacd-dd867041d05e][b70508a2-91a4-4836-bacd-dd867041d05e]]
(ert-deftest test-lpe-ng-rename-file-from-title-git-mv ()
  "With a prefix argument the file is renamed with git mv, only if tracked."
  (lpe-ng-test-with-project root
    (let ((file (lpe-ng-test--write root "draft.org" "#+title: Git Title\n"))
          (untracked (lpe-ng-test--write root "other.org" "#+title: Other\n")))
      (call-process "git" nil nil nil "-C" root "init" "-q")
      (call-process "git" nil nil nil "-C" root "add" file)
      (with-current-buffer (find-file-noselect file)
        (goto-char (point-min))
        (re-search-forward "Git")
        (replace-match "Changed")
        (lpe-ng-rename-file-from-title '(4)))
      (with-temp-buffer
        (call-process "git" nil t nil "-C" root "ls-files")
        (should (string-match-p "Changed_Title\\.org" (buffer-string)))
        (should-not (string-match-p "draft\\.org" (buffer-string))))
      ;; the index holds the saved title, without a manual git add
      (with-temp-buffer
        (call-process "git" nil t nil "-C" root "show" ":Changed_Title.org")
        (should (equal (buffer-string) "#+title: Changed Title\n")))
      (with-current-buffer (find-file-noselect untracked)
        (should-error (lpe-ng-rename-file-from-title '(4)) :type 'user-error))
      (should (f-exists-p untracked)))))
;; b70508a2-91a4-4836-bacd-dd867041d05e ends here

;; [[file:test.org::3802855c-dfb2-4e9c-8777-efc30bd48ab0][3802855c-dfb2-4e9c-8777-efc30bd48ab0]]
(ert-deftest test-lpe-ng-rename-file-from-title-saves-first ()
  "Unsaved changes are written before the file is renamed."
  (lpe-ng-test-with-project root
    (let* ((file (lpe-ng-test--write root "draft.org" "#+title: Old\n"))
           (buf (find-file-noselect file)))
      (with-current-buffer buf
        (goto-char (point-min))
        (re-search-forward "Old")
        (replace-match "New")
        (lpe-ng-rename-file-from-title))
      (should-not (f-exists-p file))
      (should (equal (f-read-text (f-join root "New.org") 'utf-8)
                     "#+title: New\n")))))
;; 3802855c-dfb2-4e9c-8777-efc30bd48ab0 ends here

;; [[file:test.org::24e7851c-724a-4d07-b700-d77e19719554][24e7851c-724a-4d07-b700-d77e19719554]]
(ert-deftest test-lpe-ng-copy-full-path ()
  "The absolute path of the visited file is copied to the kill ring."
  (lpe-ng-test-with-project root
    (let ((file (lpe-ng-test--write root "page.org" "* Test\n"))
          (kill-ring nil)
          (kill-ring-yank-pointer nil))
      (with-current-buffer (find-file-noselect file)
        (lpe-ng-copy-full-path))
      (should (equal (car kill-ring) (expand-file-name file)))
      (should (f-absolute-p (car kill-ring))))))

(ert-deftest test-lpe-ng-copy-full-path-errors ()
  "A buffer that visits no file signals a user error and copies nothing."
  (let ((kill-ring nil)
        (kill-ring-yank-pointer nil))
    (with-temp-buffer
      (should-error (lpe-ng-copy-full-path) :type 'user-error))
    (should-not kill-ring)))
;; 24e7851c-724a-4d07-b700-d77e19719554 ends here

;; [[file:test.org::4c1037a6-55e9-41d4-8c99-71e26f925f20][4c1037a6-55e9-41d4-8c99-71e26f925f20]]
(ert-deftest test-lpe-ng-delete-visited-file ()
  "After confirmation, the visited file goes to the trash and its buffer is killed."
  (lpe-ng-test-with-project root
    (let* ((file (lpe-ng-test--write root "gone.org" "* Test\n"))
           (buf (find-file-noselect file))
           (trashed nil))
      (cl-letf (((symbol-function 'y-or-n-p) (lambda (_prompt) t))
                ((symbol-function 'move-file-to-trash)
                 (lambda (f) (setq trashed f) (delete-file f))))
        (with-current-buffer buf
          (lpe-ng-delete-visited-file)))
      (should (equal trashed (expand-file-name file)))
      (should-not (f-exists-p file))
      (should-not (buffer-live-p buf)))))

(ert-deftest test-lpe-ng-delete-visited-file-declined ()
  "Nothing is trashed when the confirmation is declined."
  (lpe-ng-test-with-project root
    (let* ((file (lpe-ng-test--write root "kept.org" "* Test\n"))
           (buf (find-file-noselect file)))
      (cl-letf (((symbol-function 'y-or-n-p) (lambda (_prompt) nil))
                ((symbol-function 'move-file-to-trash)
                 (lambda (_f) (error "Must not trash the file"))))
        (with-current-buffer buf
          (lpe-ng-delete-visited-file)))
      (should (f-exists-p file))
      (should (buffer-live-p buf)))))

(ert-deftest test-lpe-ng-delete-visited-file-errors ()
  "A buffer that visits no file signals a user error."
  (with-temp-buffer
    (should-error (lpe-ng-delete-visited-file) :type 'user-error)))
;; 4c1037a6-55e9-41d4-8c99-71e26f925f20 ends here

;; [[file:test.org::1b070039-4297-4754-8044-7ec0f1f9e29a][1b070039-4297-4754-8044-7ec0f1f9e29a]]
(ert-deftest test-lpe-ng-property-tangle-follows-file-name ()
  "The :tangle of a julia property line is computed from the file name."
  (lpe-ng-test-with-project root
    (dolist (name '("Old" "New"))
      (with-temp-buffer
        (let ((buffer-file-name (f-join root (concat name ".org"))))
          (insert "#+property: header-args:julia :tangle (lpe-ng-tangle-here nil \"jl\")\n"
                  "\n* Code\n#+begin_src julia\n  1\n#+end_src\n")
          (org-mode)
          (goto-char (point-min))
          (search-forward "  1")
          (should (equal (cdr (assq :tangle (nth 2 (org-babel-get-src-block-info))))
                         (f-join root (concat name ".jl")))))))))

(ert-deftest test-lpe-ng--find-julia-vterm-buffer-follows-session ()
  "The julia-vterm buffer is found from the :session of the file name."
  (with-temp-buffer
    (let ((buffer-file-name "/tmp/Session_Test.org")
          (buf (get-buffer-create "*julia:Session_Test*")))
      (unwind-protect
          (progn
            (insert "#+property: header-args:julia-vterm :session (f-base (buffer-file-name))\n"
                    "\n* Code\n")
            (org-mode)
            (should (eq (lpe-ng--find-julia-vterm-buffer) buf)))
        (kill-buffer buf)))))

(ert-deftest test-lpe-ng--find-julia-vterm-buffer-full-property-line ()
  "The julia-vterm buffer is found when :session is followed by other header arguments."
  (with-temp-buffer
    (let ((buffer-file-name "/tmp/Session_Full_Test.org")
          (buf (get-buffer-create "*julia:Session_Full_Test*")))
      (unwind-protect
          (progn
            (insert "#+property: header-args:julia-vterm :tangle no :mkdirp yes "
                    ":session (f-base (buffer-file-name)) :exports both "
                    ":eval no-export :comments link :tangle-mode (identity #o444)\n"
                    "\n* Code\n")
            (org-mode)
            (should (eq (lpe-ng--find-julia-vterm-buffer) buf)))
        (kill-buffer buf)))))

(defconst lpe-ng-test--session-blocks
  (concat "#+property: header-args:julia-vterm :session from_file\n"
          "\nBefore.\n\n"
          "#+begin_src julia-vterm :session from_block\n"
          "  own_session\n"
          "#+end_src\n"
          "\n\n"
          "After.\n\n"
          "#+begin_src julia-vterm\n"
          "  inherited_session\n"
          "#+end_src\n\n"
          "#+begin_src emacs-lisp :session other_language\n"
          "  other_language_block\n"
          "#+end_src\n\n"
          "#+begin_src julia-vterm :session (concat \"from_\" \"lisp\") :var x=(error \"evaluated\")\n"
          "  lisp_session\n"
          "#+end_src\n")
  "Blocks with their own session, in a file with a session of its own.")

(defmacro lpe-ng-test-with-session-buffers (names &rest body)
  "Run BODY in an Org buffer holding `lpe-ng-test--session-blocks'.
A terminal buffer *julia:NAME* exists for each of NAMES meanwhile."
  (declare (indent 1))
  `(let ((terminals (mapcar (lambda (name) (get-buffer-create (format "*julia:%s*" name)))
                            ,names)))
     (unwind-protect
         (with-temp-buffer
           (insert lpe-ng-test--session-blocks)
           (org-mode)
           ,@body)
       (mapc #'kill-buffer (cl-remove-if-not #'buffer-live-p terminals)))))

(defun lpe-ng-test--session-name-at (regexp)
  "Return the name of the julia-vterm buffer found at the match of REGEXP."
  (goto-char (point-min))
  (re-search-forward regexp)
  (let ((buffer (lpe-ng--find-julia-vterm-buffer)))
    (and buffer (buffer-name buffer))))

(ert-deftest test-lpe-ng--find-julia-vterm-buffer-block-session ()
  "The session follows the position of point in the buffer."
  (lpe-ng-test-with-session-buffers '("from_file" "from_block" "from_lisp" "main")
    ;; in the block, on the #+begin_src line and on the #+end_src line
    (should (equal (lpe-ng-test--session-name-at "own_session") "*julia:from_block*"))
    (should (equal (lpe-ng-test--session-name-at ":session from_block") "*julia:from_block*"))
    (re-search-forward "#\\+end_src")
    (should (equal (buffer-name (lpe-ng--find-julia-vterm-buffer)) "*julia:from_block*"))
    ;; on the blank line just after the block: back to the file
    (forward-line 1)
    (should (looking-at-p "$"))
    (should (equal (buffer-name (lpe-ng--find-julia-vterm-buffer)) "*julia:from_file*"))
    ;; outside any block
    (should (equal (lpe-ng-test--session-name-at "Before") "*julia:from_file*"))
    (should (equal (lpe-ng-test--session-name-at "After") "*julia:from_file*"))
    ;; a block without :session inherits the session of the file
    (should (equal (lpe-ng-test--session-name-at "inherited_session") "*julia:from_file*"))
    ;; the :session of a block of another language does not count
    (should (equal (lpe-ng-test--session-name-at "other_language_block") "*julia:from_file*"))
    ;; a Lisp :session is evaluated, and the :var of the block is not
    (should (equal (lpe-ng-test--session-name-at "lisp_session") "*julia:from_lisp*"))))

(ert-deftest test-lpe-ng--find-julia-vterm-buffer-block-without-session ()
  "Without any :session, a julia-vterm block uses main, not the \"none\" default."
  (let ((main (get-buffer-create "*julia:main*")))
    (unwind-protect
        (with-temp-buffer
          (insert "#+begin_src julia-vterm\n  code\n#+end_src\n")
          (org-mode)
          (goto-char (point-min))
          (search-forward "code")
          (should (eq (lpe-ng--find-julia-vterm-buffer) main)))
      (kill-buffer main))))

(ert-deftest test-lpe-ng--find-julia-vterm-buffer-block-session-not-started ()
  "A block whose session has no buffer gives nil, not the buffer of the file."
  (lpe-ng-test-with-session-buffers '("from_file")
    (should-not (lpe-ng-test--session-name-at "own_session"))))

(ert-deftest test-lpe-ng-kill-julia-vterm-block-session ()
  "The buffer of the session of the block at point is killed, and only it."
  (lpe-ng-test-with-session-buffers '("from_file" "from_block")
    (goto-char (point-min))
    (search-forward "own_session")
    (lpe-ng-kill-julia-vterm)
    (should-not (get-buffer "*julia:from_block*"))
    (should (get-buffer "*julia:from_file*"))))

(ert-deftest test-lpe-ng-popup-julia-vterm-block-session ()
  "The buffer of the session of the block at point is displayed."
  (lpe-ng-test-with-session-buffers '("from_file" "from_block")
    (goto-char (point-min))
    (search-forward "own_session")
    (let ((current-prefix-arg '(4)))
      (lpe-ng-popup-julia-vterm))
    (should (get-buffer-window "*julia:from_block*"))
    (should-not (get-buffer-window "*julia:from_file*"))))

(ert-deftest test-lpe-ng-popup-julia-vterm-prefix-keeps-window ()
  "With a prefix argument, the julia-vterm buffer is displayed but the current window stays selected."
  (let ((buf (get-buffer-create "*julia:main*"))
        (origin (get-buffer-create "*lpe-ng-popup-origin*")))
    (unwind-protect
        (let ((win (selected-window)))
          (set-window-buffer win origin)
          (with-current-buffer origin
            (org-mode)
            (let ((current-prefix-arg '(4)))
              (lpe-ng-popup-julia-vterm)))
          (should (eq (selected-window) win))
          (should (eq (window-buffer win) origin))
          (should (get-buffer-window buf)))
      (kill-buffer buf)
      (kill-buffer origin))))
;; 1b070039-4297-4754-8044-7ec0f1f9e29a ends here

;; [[file:test.org::ef7689b7-a0c9-4ae6-aa4d-6e56fb200282][ef7689b7-a0c9-4ae6-aa4d-6e56fb200282]]
(defmacro lpe-ng-test-with-buffers (names text &rest body)
  "Run BODY in an Org buffer holding TEXT, visiting /tmp/Lang_Test.org.
A buffer exists for each of NAMES meanwhile."
  (declare (indent 2))
  `(let ((buffers (mapcar #'get-buffer-create ,names)))
     (unwind-protect
         (with-temp-buffer
           (let ((buffer-file-name "/tmp/Lang_Test.org"))
             (insert ,text)
             (org-mode)
             ,@body))
       (mapc #'kill-buffer (cl-remove-if-not #'buffer-live-p buffers)))))

(defconst lpe-ng-test--R-blocks
  (concat "#+property: header-args:R :tangle no :session (concat \"*R:\" (f-base (buffer-file-name)) \"*\")\n"
          "\n#+begin_src R :session \"*R:from_block*\"\n  own_session\n#+end_src\n"
          "\n#+begin_src R :session bare\n  bare_session\n#+end_src\n"
          "\n#+begin_src R\n  inherited_session\n#+end_src\n"
          "\n#+begin_src python :session other_language\n  other_language_block\n#+end_src\n")
  "R blocks, in a file with the R property line written by the <p snippet.")

(defun lpe-ng-test--buffer-name-at (finder regexp)
  "Return the name of the buffer returned by FINDER at the match of REGEXP."
  (goto-char (point-min))
  (re-search-forward regexp)
  (let ((buffer (funcall finder)))
    (and buffer (buffer-name buffer))))

(ert-deftest test-lpe-ng--find-R-buffer-sessions ()
  "The R buffer follows the block, then the file; the session is the buffer name."
  (lpe-ng-test-with-buffers '("*R:Lang_Test*" "*R:from_block*" "bare") lpe-ng-test--R-blocks
    (should (equal (lpe-ng-test--buffer-name-at #'lpe-ng--find-R-buffer "own_session")
                   "*R:from_block*"))
    ;; ESS names the buffer after the :session string, as is
    (should (equal (lpe-ng-test--buffer-name-at #'lpe-ng--find-R-buffer "bare_session")
                   "bare"))
    (should (equal (lpe-ng-test--buffer-name-at #'lpe-ng--find-R-buffer "inherited_session")
                   "*R:Lang_Test*"))
    ;; the :session of a block of another language does not count
    (should (equal (lpe-ng-test--buffer-name-at #'lpe-ng--find-R-buffer "other_language_block")
                   "*R:Lang_Test*"))))

(ert-deftest test-lpe-ng--find-R-buffer-default-and-not-started ()
  "Without :session the buffer is *R:main*; a session that is not started gives nil."
  (lpe-ng-test-with-buffers '("*R:main*") "#+begin_src R\n  code\n#+end_src\n"
    (should (equal (lpe-ng-test--buffer-name-at #'lpe-ng--find-R-buffer "code") "*R:main*")))
  (lpe-ng-test-with-buffers '() "#+begin_src R :session \"*R:absent*\"\n  code\n#+end_src\n"
    (should-not (lpe-ng-test--buffer-name-at #'lpe-ng--find-R-buffer "code"))))

(ert-deftest test-lpe-ng-kill-and-popup-R ()
  "The R buffer of the session at point is displayed, then killed, and only it."
  (lpe-ng-test-with-buffers '("*R:Lang_Test*" "*R:from_block*") lpe-ng-test--R-blocks
    (goto-char (point-min))
    (search-forward "own_session")
    (let ((current-prefix-arg '(4)))
      (lpe-ng-popup-R))
    (should (get-buffer-window "*R:from_block*"))
    (should-not (get-buffer-window "*R:Lang_Test*"))
    (lpe-ng-kill-R)
    (should-not (get-buffer "*R:from_block*"))
    (should (get-buffer "*R:Lang_Test*"))))

(defconst lpe-ng-test--python-blocks
  (concat "#+property: header-args:python :tangle no :session (concat \"*Python:\" (f-base (buffer-file-name)) \"*\")\n"
          "\n#+begin_src python :session \"*Python:from_block*\"\n  own_session\n#+end_src\n"
          "\n#+begin_src python :session bare\n  bare_session\n#+end_src\n"
          "\n#+begin_src python\n  inherited_session\n#+end_src\n"
          "\n#+begin_src R :session other_language\n  other_language_block\n#+end_src\n")
  "Python blocks, in a file with the Python property line written by the <p snippet.")

(ert-deftest test-lpe-ng--python-session-buffer-name ()
  "Asterisks are added around a session name that has none, as Org does."
  (should (equal (lpe-ng--python-session-buffer-name "foo") "*foo*"))
  (should (equal (lpe-ng--python-session-buffer-name "*Python:foo*") "*Python:foo*")))

(ert-deftest test-lpe-ng--find-python-buffer-sessions ()
  "The Python buffer follows the block, then the file."
  (lpe-ng-test-with-buffers '("*Python:Lang_Test*" "*Python:from_block*" "*bare*")
      lpe-ng-test--python-blocks
    (should (equal (lpe-ng-test--buffer-name-at #'lpe-ng--find-python-buffer "own_session")
                   "*Python:from_block*"))
    (should (equal (lpe-ng-test--buffer-name-at #'lpe-ng--find-python-buffer "bare_session")
                   "*bare*"))
    (should (equal (lpe-ng-test--buffer-name-at #'lpe-ng--find-python-buffer "inherited_session")
                   "*Python:Lang_Test*"))
    (should (equal (lpe-ng-test--buffer-name-at #'lpe-ng--find-python-buffer "other_language_block")
                   "*Python:Lang_Test*"))))

(ert-deftest test-lpe-ng--find-python-buffer-default-and-not-started ()
  "Without :session the buffer is *Python:main*; a session that is not started gives nil."
  (lpe-ng-test-with-buffers '("*Python:main*") "#+begin_src python\n  code\n#+end_src\n"
    (should (equal (lpe-ng-test--buffer-name-at #'lpe-ng--find-python-buffer "code")
                   "*Python:main*")))
  (lpe-ng-test-with-buffers '() "#+begin_src python :session absent\n  code\n#+end_src\n"
    (should-not (lpe-ng-test--buffer-name-at #'lpe-ng--find-python-buffer "code"))))

(ert-deftest test-lpe-ng-kill-and-popup-python ()
  "The Python buffer of the session at point is displayed, then killed, and only it."
  (lpe-ng-test-with-buffers '("*Python:Lang_Test*" "*Python:from_block*") lpe-ng-test--python-blocks
    (goto-char (point-min))
    (search-forward "own_session")
    (let ((current-prefix-arg '(4)))
      (lpe-ng-popup-python))
    (should (get-buffer-window "*Python:from_block*"))
    (should-not (get-buffer-window "*Python:Lang_Test*"))
    (lpe-ng-kill-python)
    (should-not (get-buffer "*Python:from_block*"))
    (should (get-buffer "*Python:Lang_Test*"))))
;; ef7689b7-a0c9-4ae6-aa4d-6e56fb200282 ends here

;; [[file:test.org::3c1f0d7e-9b2a-4e8f-a6d5-7b9c2e4f1a08][3c1f0d7e-9b2a-4e8f-a6d5-7b9c2e4f1a08]]
(ert-deftest test-lpe-ng-remove-all-results ()
  "The results of every Babel source block are removed, the code is kept."
  (with-temp-buffer
    (org-mode)
    (insert "#+begin_src emacs-lisp\n  (+ 1 1)\n#+end_src\n\n#+RESULTS:\n: 2\n\n"
            "#+begin_src emacs-lisp\n  (+ 2 2)\n#+end_src\n\n#+RESULTS:\n: 4\n")
    (lpe-ng-remove-all-results)
    (goto-char (point-min))
    (should-not (re-search-forward "#\\+RESULTS:" nil t))
    (should (string-match-p "(\\+ 2 2)" (buffer-string)))))

(ert-deftest test-lpe-ng-regenerate-uuids ()
  "UUID names are regenerated, other names are kept, results are removed."
  (with-temp-buffer
    (org-mode)
    (insert "#+name: 11111111-1111-1111-1111-111111111111\n"
            "#+begin_src emacs-lisp\n  1\n#+end_src\n\n#+RESULTS: 11111111-1111-1111-1111-111111111111\n: 1\n\n"
            "#+name: my-block\n"
            "#+begin_src emacs-lisp\n  2\n#+end_src\n")
    (lpe-ng-regenerate-uuids)
    (goto-char (point-min))
    (should-not (re-search-forward "#\\+RESULTS:" nil t))
    (goto-char (point-min))
    (should (re-search-forward "^#\\+name: \\(.+\\)$" nil t))
    (let ((uuid (match-string 1)))
      (should-not (equal uuid "11111111-1111-1111-1111-111111111111"))
      (should (string-match-p
               "\\`[[:xdigit:]]\\{8\\}-[[:xdigit:]]\\{4\\}-[[:xdigit:]]\\{4\\}-[[:xdigit:]]\\{4\\}-[[:xdigit:]]\\{12\\}\\'"
               uuid)))
    (should (string-match-p "^#\\+name: my-block$" (buffer-string)))))

(ert-deftest test-lpe-ng-regenerate-uuids-needs-org-mode ()
  "Regenerating UUIDs outside Org mode signals a user error."
  (with-temp-buffer
    (emacs-lisp-mode)
    (should-error (lpe-ng-regenerate-uuids) :type 'user-error)))
;; 3c1f0d7e-9b2a-4e8f-a6d5-7b9c2e4f1a08 ends here

;; [[file:test.org::b54eb57a-9797-43de-85fa-21f4ed7ffd2c][b54eb57a-9797-43de-85fa-21f4ed7ffd2c]]
(ert-deftest test-lpe-ng-ensure-src-block-names ()
  "Unnamed blocks get a UUID name, named blocks are left untouched."
  (with-temp-buffer
    (org-mode)
    (insert "#+begin_src emacs-lisp\n  1\n#+end_src\n\n"
            "#+name: my-block\n"
            "#+begin_src emacs-lisp\n  2\n#+end_src\n")
    (lpe-ng-ensure-src-block-names)
    (goto-char (point-min))
    (should (re-search-forward "^#\\+name: \\(.+\\)$" nil t))
    (should (string-match-p
             "\\`[[:xdigit:]]\\{8\\}-[[:xdigit:]]\\{4\\}-[[:xdigit:]]\\{4\\}-[[:xdigit:]]\\{4\\}-[[:xdigit:]]\\{12\\}\\'"
             (match-string 1)))
    (should (string-match-p "^#\\+name: my-block$" (buffer-string)))
    (goto-char (point-min))
    (should (= (count-matches "^#\\+name: ") 2))
    ;; a second run changes nothing
    (lpe-ng-ensure-src-block-names)
    (goto-char (point-min))
    (should (= (count-matches "^#\\+name: ") 2))))

(ert-deftest test-lpe-ng-ensure-src-block-names-needs-org-mode ()
  "Ensuring block names outside Org mode signals a user error."
  (with-temp-buffer
    (emacs-lisp-mode)
    (should-error (lpe-ng-ensure-src-block-names) :type 'user-error)))
;; b54eb57a-9797-43de-85fa-21f4ed7ffd2c ends here

;; [[file:test.org::bd1cba8a-4841-43bd-b2d5-31cc1840064e][bd1cba8a-4841-43bd-b2d5-31cc1840064e]]
(ert-deftest test-lpe-ng--publish-initialize ()
  "The Org, data and parent projects are registered, without duplicates."
  (lpe-ng-test-with-project root
    (let ((org-publish-project-alist nil)
          (name (lpe-ng-project-name)))
      (should (equal (lpe-ng--publish-initialize) name))
      (should (assoc (concat name "-org") org-publish-project-alist))
      (should (assoc (concat name "-data") org-publish-project-alist))
      (should (assoc name org-publish-project-alist))
      ;; a second call replaces the entries instead of adding new ones
      (lpe-ng--publish-initialize)
      (should (= (length org-publish-project-alist) 3))
      ;; the excluded paths (tmp/ by default) and doc/ are not published
      (dolist (project (list (concat name "-org") (concat name "-data")))
        (let ((exclude (plist-get (cdr (assoc project org-publish-project-alist)) :exclude)))
          (should (string-match-p exclude "tmp/notes.org"))
          (should (string-match-p exclude "tmp/figure.png"))
          (should (string-match-p exclude "doc/index.org"))
          (should-not (string-match-p exclude "sandbox/notes.org")))))))

(ert-deftest test-lpe-ng--publish-initialize-home-url ()
  "The Home and Up links go to the local index.html, or to `lpe-ng-publish-home-url'."
  (lpe-ng-test-with-project root
    (let ((org-publish-project-alist nil)
          (name (lpe-ng-project-name)))
      (cl-flet ((link (prop)
                  (plist-get (cdr (assoc (concat name "-org") org-publish-project-alist))
                             prop)))
        (let ((lpe-ng-publish-home-url nil)
              (local (concat "file://" (expand-file-name "index.html" (lpe-ng-publish-dir)))))
          (lpe-ng--publish-initialize)
          (should (equal (link :html-link-home) local))
          (should (equal (link :html-link-up) local)))
        (let ((lpe-ng-publish-home-url "https://example.org/project/index.html"))
          (lpe-ng--publish-initialize)
          (should (equal (link :html-link-home) lpe-ng-publish-home-url))
          (should (equal (link :html-link-up) lpe-ng-publish-home-url)))))))

(ert-deftest test-lpe-ng-publish-project ()
  "Publishing calls `org-publish' and leaves the user's projects untouched."
  (lpe-ng-test-with-project root
    (let ((org-publish-project-alist '(("existing" . nil)))
          (calls nil))
      (cl-letf (((symbol-function 'org-publish)
                 (lambda (name force) (push (list name force) calls)))
                ((symbol-function 'lpe-ng--publish-remove-project-cache)
                 #'ignore))
        (lpe-ng-publish-project)
        (lpe-ng-publish-project t))
      (should (equal (reverse calls)
                     (list (list (lpe-ng-project-name) nil)
                           (list (lpe-ng-project-name) t))))
      (should (equal org-publish-project-alist '(("existing" . nil)))))))

(ert-deftest test-lpe-ng--publish-remove-project-cache ()
  "Only the cache files of the project are removed, and the cache in memory is emptied."
  (lpe-ng-test-with-project root
    (let* ((org-publish-timestamp-directory (file-name-as-directory
                                             (expand-file-name "timestamps" root)))
           (org-publish-cache (make-hash-table :test 'equal))
           (name (lpe-ng-project-name))
           (own (list (concat name "-org.cache") (concat name "-data.cache")))
           (other "other-project-org.cache"))
      (make-directory org-publish-timestamp-directory t)
      (dolist (file (cons other own))
        (lpe-ng-test--write org-publish-timestamp-directory file "(setq x 1)\n"))
      (lpe-ng--publish-remove-project-cache name)
      (dolist (file own)
        (should-not (file-exists-p (expand-file-name file org-publish-timestamp-directory))))
      (should (file-exists-p (expand-file-name other org-publish-timestamp-directory)))
      (should-not org-publish-cache)
      ;; no cache file: nothing to remove, no error
      (lpe-ng--publish-remove-project-cache name))))

(ert-deftest test-lpe-ng-publish-project-force-cache ()
  "Only a forced publication removes the cache of the project, before `org-publish'."
  (lpe-ng-test-with-project root
    (let ((org-publish-project-alist nil)
          (events nil))
      (cl-letf (((symbol-function 'org-publish)
                 (lambda (_name _force) (push 'publish events)))
                ((symbol-function 'lpe-ng--publish-remove-project-cache)
                 (lambda (name) (push (list 'remove name) events))))
        (lpe-ng-publish-project)
        (should (equal events '(publish)))
        (setq events nil)
        (lpe-ng-publish-project t)
        (should (equal (reverse events)
                       (list (list 'remove (lpe-ng-project-name)) 'publish)))))))

(ert-deftest test-lpe-ng-publish-project-sitemap-buffer ()
  "The buffer visiting the sitemap is killed before publishing."
  (lpe-ng-test-with-project root
    (let* ((org-publish-project-alist nil)
           (sitemap (lpe-ng-test--write root "index.org" "#+TITLE: old\n"))
           (buffer (find-file-noselect sitemap))
           visiting)
      (cl-letf (((symbol-function 'org-publish)
                 (lambda (_name _force)
                   (setq visiting (find-buffer-visiting sitemap)))))
        (lpe-ng-publish-project))
      (should-not (buffer-live-p buffer))
      (should-not visiting))))

(ert-deftest test-lpe-ng-publish-project-sitemap-buffer-modified ()
  "A sitemap buffer with unsaved changes stops the publication."
  (lpe-ng-test-with-project root
    (let* ((org-publish-project-alist nil)
           (sitemap (lpe-ng-test--write root "index.org" "#+TITLE: old\n"))
           (buffer (find-file-noselect sitemap))
           (called nil))
      (with-current-buffer buffer (insert "edit\n"))
      (cl-letf (((symbol-function 'org-publish)
                 (lambda (_name _force) (setq called t))))
        (should-error (lpe-ng-publish-project) :type 'user-error))
      (should (buffer-live-p buffer))
      (should-not called))))

(ert-deftest test-lpe-ng-publish-project-bibliography ()
  "The bibliography file is the global bibliography while publishing, then restored."
  (lpe-ng-test-with-project root
    (let ((org-cite-global-bibliography '("user.bib"))
          (lpe-ng-bibliography-file "refs/test.bib")
          seen)
      (cl-letf (((symbol-function 'org-publish)
                 (lambda (_name _force) (setq seen org-cite-global-bibliography))))
        (lpe-ng-publish-project))
      (should (equal seen (list (expand-file-name "refs/test.bib"))))
      (should (equal org-cite-global-bibliography '("user.bib")))
      ;; nil leaves the user's global bibliography untouched
      (let ((lpe-ng-bibliography-file nil))
        (cl-letf (((symbol-function 'org-publish)
                   (lambda (_name _force) (setq seen org-cite-global-bibliography))))
          (lpe-ng-publish-project))
        (should (equal seen '("user.bib")))))))

(defvar lpe-ng-test--extra-files nil
  "A list of extra ID files, named by a symbol in `org-id-extra-files'.")

(ert-deftest test-lpe-ng-publish-project-id-extra-files ()
  "The project's Org files are added to `org-id-extra-files' while publishing."
  (lpe-ng-test-with-project root
    (lpe-ng-test--write root "a.org" "* A\n")
    (lpe-ng-test--write root "sub/b.org" "* B\n")
    (let ((files (lpe-ng-files-ext-exclude-path "org"))
          seen)
      (cl-letf (((symbol-function 'org-publish)
                 (lambda (_name _force) (setq seen org-id-extra-files))))
        ;; a list: kept after the project's files, and restored
        (let ((org-id-extra-files '("/elsewhere/user.org")))
          (lpe-ng-publish-project)
          (should (equal seen (append files '("/elsewhere/user.org"))))
          (should (equal org-id-extra-files '("/elsewhere/user.org"))))
        ;; a symbol naming the list (the default of Org)
        (let ((lpe-ng-test--extra-files '("/elsewhere/named.org"))
              (org-id-extra-files 'lpe-ng-test--extra-files))
          (lpe-ng-publish-project)
          (should (equal seen (append files '("/elsewhere/named.org")))))
        ;; a symbol that is not bound (org-agenda not loaded)
        (let ((org-id-extra-files 'lpe-ng-test--unbound-extra-files))
          (lpe-ng-publish-project)
          (should (equal seen files)))))))

(ert-deftest test-lpe-ng-publish-project-resolves-id-links ()
  "An id: link to a closed file of the project is resolved, even when Org
does not know its ID yet. Org Publish really runs here, with a temporary
ID database and timestamp directory."
  (lpe-ng-test-with-project root
    (lpe-ng-test--write root "sub/a.org"
                        (concat ":PROPERTIES:\n:ID:       aaaaaaaa-1111-4111-8111-111111111111\n"
                                ":END:\n#+title: A\n\nText A.\n"))
    (lpe-ng-test--write root "sub/b.org"
                        (concat ":PROPERTIES:\n:ID:       bbbbbbbb-2222-4222-8222-222222222222\n"
                                ":END:\n#+title: B\n\nText B.\n"))
    (lpe-ng-test--write root "sub/README.org"
                        (concat "#+title: README\n\n"
                                "- [[id:aaaaaaaa-1111-4111-8111-111111111111][A]]\n"
                                "- [[id:bbbbbbbb-2222-4222-8222-222222222222][B]]\n"))
    (let ((org-id-locations-file (expand-file-name "org-id-locations" root))
          (org-id-locations nil)
          (org-id-files nil)
          (org-id-track-globally t)
          (org-agenda-files nil)
          (org-id-extra-files nil)
          (org-export-with-broken-links 'mark)
          (org-publish-timestamp-directory (expand-file-name "timestamps/" root))
          (org-publish-cache nil)
          (lpe-ng-bibliography-file nil)
          (inhibit-message t)
          ;; a.org is open, b.org is not: Org knows neither ID
          (open (find-file-noselect (expand-file-name "sub/a.org" root))))
      (unwind-protect
          (progn
            (lpe-ng-publish-project t)
            (let ((html (f-read-text (expand-file-name "sub/README.html" (lpe-ng-publish-dir)))))
              (should-not (string-match-p "BROKEN LINK" html))
              (should (string-match-p "href=\"b\\.html" html))))
        (kill-buffer open)))))

(ert-deftest test-lpe-ng-browse-published-project ()
  "The index.html page of the published project is opened."
  (lpe-ng-test-with-project root
    (let (opened)
      (cl-letf (((symbol-function 'browse-url-of-file)
                 (lambda (file) (setq opened file))))
        (lpe-ng-browse-published-project))
      (should (equal opened
                     (expand-file-name "index.html" (lpe-ng-publish-dir)))))))

(ert-deftest test-lpe-ng-publish-needs-a-project ()
  "Publishing outside a project signals a user error."
  (lpe-ng-test-without-project
    (should-error (lpe-ng-publish-project) :type 'user-error)))
;; bd1cba8a-4841-43bd-b2d5-31cc1840064e ends here

;; [[file:test.org::133b7e2c-1e07-4057-b1c2-2fd639d7a783][133b7e2c-1e07-4057-b1c2-2fd639d7a783]]
(ert-deftest test-lpe-ng-tangle-project-files ()
  "Every Org file of the project is tangled."
  (lpe-ng-test-with-project root
    (lpe-ng-test--write root "a.org"
                        (concat "#+begin_src emacs-lisp :tangle out.el :comments no\n"
                                "  (+ 1 1)\n"
                                "#+end_src\n"))
    (should (= (lpe-ng-tangle-project-files) 1))
    (should (f-exists-p (f-join root "out.el")))))

(ert-deftest test-lpe-ng-tangle-deactivates-the-mark ()
  "An active region in the buffer of an Org file is cancelled before tangling."
  (lpe-ng-test-with-project root
    (lpe-ng-test--write root "a.org"
                        (concat "* Title\n"
                                "#+begin_src emacs-lisp :tangle out.el :comments no\n"
                                "  (+ 1 1)\n"
                                "#+end_src\n"))
    (let ((buffer (find-file-noselect (f-join root "a.org")))
          (transient-mark-mode t))
      (unwind-protect
          (progn
            (with-current-buffer buffer
              ;; select the heading only, outside of the block
              (goto-char (point-min))
              (push-mark (line-end-position) t t)
              (should (region-active-p)))
            (should (= (lpe-ng-tangle-project-files) 1))
            (should (f-exists-p (f-join root "out.el")))
            (with-current-buffer buffer
              (should-not (region-active-p))))
        (kill-buffer buffer)))))

(ert-deftest test-lpe-ng-tangle-rereads-the-property-lines ()
  "A buffer whose #+property line changed on disk is tangled with the new line.
Reverting the buffer while preserving its mode, as `auto-revert-mode'
does, does not reread the property lines: without a refresh, the
blocks would still be tangled to the old target."
  (lpe-ng-test-with-project root
    (let ((page (lambda (target)
                  (concat "#+property: header-args:emacs-lisp :tangle " target " :comments no\n"
                          "#+begin_src emacs-lisp\n"
                          "  (+ 1 1)\n"
                          "#+end_src\n"))))
      (lpe-ng-test--write root "a.org" (funcall page "old.el"))
      (let ((buffer (find-file-noselect (f-join root "a.org"))))
        (unwind-protect
            (progn
              (lpe-ng-test--write root "a.org" (funcall page "new.el"))
              (with-current-buffer buffer (revert-buffer t t t))
              (should (= (lpe-ng-tangle-project-files) 1))
              (should (f-exists-p (f-join root "new.el")))
              (should-not (f-exists-p (f-join root "old.el"))))
          (kill-buffer buffer))))))

(ert-deftest test-lpe-ng-run-project-files ()
  "All blocks are executed, errors are counted but do not stop the run."
  (lpe-ng-test-with-project root
    (let ((src (concat "#+begin_src emacs-lisp\n" "  1\n" "#+end_src\n"))
          (lpe-ng-test--counter 0))
      (lpe-ng-test--write root "good.org" src)
      (lpe-ng-test--write root "bad.org" src)
      (cl-letf (((symbol-function 'org-babel-execute-src-block)
                 (lambda (&rest _)
                   (cl-incf lpe-ng-test--counter)
                   (when (equal (f-filename (buffer-file-name)) "bad.org")
                     (error "Boom")))))
        (should-not (lpe-ng-run-project-files))
        (should (= lpe-ng-test--counter 2))
        ;; without the failing file, everything succeeds
        (delete-file (f-join root "bad.org"))
        (setq lpe-ng-test--counter 0)
        (should (lpe-ng-run-project-files))
        (should (= lpe-ng-test--counter 1))))))

(ert-deftest test-lpe-ng-run-project-files-dir ()
  "Only the Org files below the given directory are executed."
  (lpe-ng-test-with-project root
    (let ((src (concat "#+begin_src emacs-lisp\n" "  1\n" "#+end_src\n"))
          executed)
      (lpe-ng-test--write root "a.org" src)
      (lpe-ng-test--write root "sandbox/b.org" src)
      (lpe-ng-test--write root "sandbox/sub/c.org" src)
      (lpe-ng-test--write root "sandbox-other/d.org" src)
      (cl-letf (((symbol-function 'org-babel-execute-src-block)
                 (lambda (&rest _)
                   (push (f-filename (buffer-file-name)) executed))))
        ;; relative to the project root
        (should (lpe-ng-run-project-files "sandbox"))
        (should (equal (sort executed #'string<) '("b.org" "c.org")))
        ;; absolute
        (setq executed nil)
        (should (lpe-ng-run-project-files (f-join root "sandbox/sub")))
        (should (equal executed '("c.org")))
        ;; nil: the whole project
        (setq executed nil)
        (should (lpe-ng-run-project-files))
        (should (= (length executed) 4))
        ;; outside the project, or not a directory
        (should-error (lpe-ng-run-project-files
                       (f-parent (directory-file-name root)))
                      :type 'user-error)
        (should-error (lpe-ng-run-project-files "no-such-dir")
                      :type 'user-error)))))

(ert-deftest test-lpe-ng-run-test ()
  "Only the block named \"test\" is executed, if any."
  (let ((lpe-ng-test--counter 0))
    (cl-letf (((symbol-function 'org-babel-execute-src-block)
               (lambda (&rest _) (cl-incf lpe-ng-test--counter))))
      (with-temp-buffer
        (org-mode)
        (insert lpe-ng-test--test-block)
        (goto-char (point-min))
        (lpe-ng-run-test))
      (should (= lpe-ng-test--counter 1))
      (with-temp-buffer
        (org-mode)
        (insert "* Heading\nNo test block here.\n")
        (lpe-ng-run-test))
      (should (= lpe-ng-test--counter 1)))))

(ert-deftest test-lpe-ng-run-test-project-files ()
  "The test block of every Org file of the project is run."
  (lpe-ng-test-with-project root
    (lpe-ng-test--write root "a.org" lpe-ng-test--test-block)
    (lpe-ng-test--write root "sub/b.org" lpe-ng-test--test-block)
    (lpe-ng-test--write root "c.org" "* No test block\n")
    (let ((lpe-ng-test--counter 0))
      (cl-letf (((symbol-function 'org-babel-execute-src-block)
                 (lambda (&rest _) (cl-incf lpe-ng-test--counter))))
        (lpe-ng-run-test-project-files))
      (should (= lpe-ng-test--counter 2)))))

(ert-deftest test-lpe-ng-run-test-project-files-saves-project-only ()
  "Modified buffers of the project are saved, the ones outside it are not."
  (let* ((outside (make-temp-file "lpe-ng-outside-" nil ".txt" "on disk\n"))
         (outside-buffer (find-file-noselect outside)))
    (unwind-protect
        (progn
          (with-current-buffer outside-buffer
            (goto-char (point-max))
            (insert "unsaved\n"))
          (lpe-ng-test-with-project root
            (let* ((inside (lpe-ng-test--write root "a.org" "* Title\n"))
                   (inside-buffer (find-file-noselect inside)))
              (with-current-buffer inside-buffer
                (goto-char (point-max))
                (insert "unsaved\n"))
              (lpe-ng-run-test-project-files)
              (should (equal (f-read-text inside) "* Title\nunsaved\n"))))
          (should (buffer-modified-p outside-buffer))
          (should (equal (f-read-text outside) "on disk\n")))
      (with-current-buffer outside-buffer
        (set-buffer-modified-p nil))
      (kill-buffer outside-buffer)
      (delete-file outside))))

(ert-deftest test-lpe-ng-project-commands-need-a-project ()
  "Project-wide commands signal an error outside a project."
  (lpe-ng-test-without-project
    (dolist (fn '(lpe-ng-run-project-files
                  lpe-ng-run-test-project-files))
      (should-error (funcall fn)))))
;; 133b7e2c-1e07-4057-b1c2-2fd639d7a783 ends here

;; [[file:test.org::10ac9549-4756-4ff1-b0f6-3d7fd8b9d8f2][10ac9549-4756-4ff1-b0f6-3d7fd8b9d8f2]]
(defconst lpe-ng-test--wrapped-block
  (concat "#+begin_src emacs-lisp :results value :wrap src md\n"
          "  (+ 1 1)\n"
          "#+end_src\n")
  "A block whose result is wrapped as a source block in an unknown language.")

(ert-deftest test-lpe-ng--result-src-block-p ()
  "Only the source blocks under #+RESULTS: are results."
  (lpe-ng-test-with-org-buffer
      "#+begin_src emacs-lisp\n  1\n#+end_src\n" "#+begin_src"
    (should-not (lpe-ng--result-src-block-p)))
  (lpe-ng-test-with-org-buffer
      "#+begin_src no-such-language\n  1\n#+end_src\n" "#+begin_src"
    ;; unknown language, but code: not a result
    (should-not (lpe-ng--result-src-block-p)))
  (lpe-ng-test-with-org-buffer
      (concat "#+name: blk\n#+begin_src emacs-lisp\n  1\n#+end_src\n\n"
              "#+RESULTS: blk\n#+begin_src emacs-lisp\n  1\n#+end_src\n")
      "#+RESULTS: blk\n#+begin_src"
    ;; executable language, but a result
    (should (lpe-ng--result-src-block-p))))

(ert-deftest test-lpe-ng-run-project-files-unknown-language ()
  "A code block in a language Babel cannot execute is an error, not skipped."
  (lpe-ng-test-with-project root
    (let ((org-confirm-babel-evaluate nil))
      (lpe-ng-test--write root "a.org"
                          "#+begin_src no-such-language\n  1\n#+end_src\n")
      (should-not (lpe-ng-run-project-files)))))

(ert-deftest test-lpe-ng-run-project-files-wrapped-results ()
  "A result wrapped as a source block is skipped, and the run succeeds.
The results are saved to disk, and a second run is still successful."
  (lpe-ng-test-with-project root
    (let ((org-confirm-babel-evaluate nil))
      (lpe-ng-test--write root "a.org" lpe-ng-test--wrapped-block)
      (should (lpe-ng-run-project-files))
      (let ((on-disk (f-read-text (f-join root "a.org"))))
        (should (string-match-p "#\\+RESULTS:\n#\\+begin_src md\n2\n#\\+end_src" on-disk)))
      ;; the result block is now present: it must still be skipped
      (should (lpe-ng-run-project-files)))))

(ert-deftest test-lpe-ng-run-project-files-saves-project-only ()
  "Modified buffers outside the project are neither saved nor touched."
  (let* ((outside (make-temp-file "lpe-ng-outside-" nil ".txt" "on disk\n"))
         (outside-buffer (find-file-noselect outside)))
    (unwind-protect
        (progn
          (with-current-buffer outside-buffer
            (goto-char (point-max))
            (insert "unsaved\n"))
          (lpe-ng-test-with-project root
            (let ((org-confirm-babel-evaluate nil))
              (lpe-ng-test--write root "a.org" lpe-ng-test--wrapped-block)
              (should (lpe-ng-run-project-files))))
          (should (buffer-modified-p outside-buffer))
          (should (equal (f-read-text outside) "on disk\n")))
      (with-current-buffer outside-buffer
        (set-buffer-modified-p nil))
      (kill-buffer outside-buffer)
      (delete-file outside))))

(ert-deftest test-lpe-ng--buffer-in-project-p ()
  "Only buffers visiting a file below the root belong to the project."
  (lpe-ng-test-with-project root
    (let ((inside (find-file-noselect (lpe-ng-test--write root "a.org"))))
      (should (lpe-ng--buffer-in-project-p root inside)))
    (with-temp-buffer
      ;; no file
      (should-not (lpe-ng--buffer-in-project-p root)))
    (let ((sibling (f-join (f-parent root) "myproject-other/b.org")))
      ;; a common prefix of names is not enough
      (with-temp-buffer
        (setq buffer-file-name sibling)
        (should-not (lpe-ng--buffer-in-project-p root))
        (setq buffer-file-name nil)))))
;; 10ac9549-4756-4ff1-b0f6-3d7fd8b9d8f2 ends here
