;; [[file:test.org::13db24e6-175a-4037-89b3-22744a8c94f2][13db24e6-175a-4037-89b3-22744a8c94f2]]
(add-to-list 'load-path
	       (file-name-directory
		(directory-file-name
		 (file-name-directory load-file-name))))

(require 'ert)
(require 'project)
(require 'f)
(require 'ob-core)
(require 'cl-lib)
(require 'lpe-ng)
;; 13db24e6-175a-4037-89b3-22744a8c94f2 ends here

;; [[file:test.org::8d2a4b1a-5e6f-4c3d-9e8f-1a2b3c4d5e6f][8d2a4b1a-5e6f-4c3d-9e8f-1a2b3c4d5e6f]]
(ert-deftest test-lpe-ng-project-root ()
  "Test that lpe-ng-project-root returns a valid directory."
  (let ((root (lpe-ng--project-root)))
    (should (stringp root))
    (should (file-directory-p root))))
;; 8d2a4b1a-5e6f-4c3d-9e8f-1a2b3c4d5e6f ends here

;; [[file:test.org::9c1e2f3a-4b5c-4d6e-8f70-2a3b4c5d6e7f][9c1e2f3a-4b5c-4d6e-8f70-2a3b4c5d6e7f]]
(ert-deftest test-lpe-ng-project-name ()
  "Test that lpe-ng-project-name returns a non-empty string."
  (let ((name (lpe-ng--project-name)))
    (should (stringp name))
    (should (not (string-empty-p name)))))
;; 9c1e2f3a-4b5c-4d6e-8f70-2a3b4c5d6e7f ends here

;; [[file:test.org::441c7a47-5a32-4837-a008-a815fd557043][441c7a47-5a32-4837-a008-a815fd557043]]
(ert-deftest test-lpe-ng--normalize-path ()
  "Test lpe-ng--normalize-path normalizes and filters paths."
  (when (string-equal (lpe-ng--project-name) "lpe-ng.el")
    (let ((root (lpe-ng--project-root)))
      ;; Test with valid project files
      (let ((files (list "lpe-ng.org"
                         (f-join root "test" "test.org")
                         (f-join root "does_not_exist.org"))))
        (should (equal
		 (lpe-ng--normalize-path files)
		 (list (f-join root "lpe-ng.org") (f-join root "test" "test.org")))))

      ;; Test with files outside the project (should be filtered out)
      (let ((files (list (f-join root "lpe-ng.org")
                         "/tmp/outside.txt")))
	(should (equal
		 (lpe-ng--normalize-path files)
		 (list (f-join root "lpe-ng.org")))))
      
      (let ((original (symbol-function 'lpe-ng--project-root)))
	(unwind-protect
            (progn
	      (fset 'lpe-ng--project-root (lambda () nil))
	      (should (null (lpe-ng--normalize-path (list "some/file.txt")))))
	  (fset 'lpe-ng--project-root original))))))
;; 441c7a47-5a32-4837-a008-a815fd557043 ends here

;; [[file:test.org::0caa6429-1426-40fc-b838-0a3f4d661a60][0caa6429-1426-40fc-b838-0a3f4d661a60]]
(ert-deftest test-lpe-ng--exclude-path ()
  "Test lpe-ng--exclude-path filters files under excluded directories."
  (when (string-equal (lpe-ng--project-name) "lpe-ng.el")
    (let ((root (lpe-ng--project-root)))
      ;; Test 1: Exclude files under "test/" directory
      (let ((files (list (f-join root "test" "test.org")
                         (f-join root "README.org")
                         (f-join root "lpe-ng.org")))
            (excluded '("test")))
        (let ((filtered (lpe-ng--exclude-path files excluded)))
          ;; test/test.org should be excluded
          (should (not (member (f-join root "test" "test.org") filtered)))
          ;; README.org and lpe-ng.org should remain
          (should (member (f-join root "README.org") filtered))
          (should (member (f-join root "lpe-ng.org") filtered))))

      ;; Test 2: Exclude files under multiple directories
      (let ((files (list (f-join root "test" "test.org")
                         (f-join root "README.org")
                         (f-join root "lpe-ng.org")))
            (excluded '("test" "data")))
        (let ((filtered (lpe-ng--exclude-path files excluded)))
          ;; test/test.org should be excluded
          (should (not (member (f-join root "test" "test.org") filtered)))
          ;; README.org and lpe-ng.org should remain
          (should (member (f-join root "README.org") filtered))
          (should (member (f-join root "lpe-ng.org") filtered))))

      ;; Test 3: Empty excluded-paths keeps everything
      (let ((files (list (f-join root "test" "test.org")
                         (f-join root "README.org")
                         (f-join root "lpe-ng.org")))
            (excluded '()))
        (let ((filtered (lpe-ng--exclude-path files excluded)))
          (should (equal (length filtered) 3)))))))
;; 0caa6429-1426-40fc-b838-0a3f4d661a60 ends here

;; [[file:test.org::test-lpe-ng--get-babel-block-lang][test-lpe-ng--get-babel-block-lang]]
(ert-deftest test-lpe-ng--get-babel-block-lang ()
  "Test lpe-ng--get-babel-block-lang returns the block language at point."
  (let ((org-src (concat "* Heading\n"
                         "#+name: my-block\n"
                         "#+begin_src julia\n"
                         "  println(\"Hello\")\n"
                         "#+end_src\n")))
    (with-temp-buffer
      (org-mode)
      (insert org-src)
      ;; Move point inside the source block body
      (goto-char (point-min))
      (search-forward "println")
      (should (equal (lpe-ng--get-babel-block-lang) "julia"))
      ;; Outside any block there is no language
      (goto-char (point-min))
      (should (null (lpe-ng--get-babel-block-lang))))))
;; test-lpe-ng--get-babel-block-lang ends here

;; [[file:test.org::test-lpe-ng--get-babel-block-lang-ext][test-lpe-ng--get-babel-block-lang-ext]]
(ert-deftest test-lpe-ng--get-babel-block-lang-ext ()
  "Test lpe-ng--get-babel-block-lang-ext returns the file extension for the block language."
  (let ((org-babel-tangle-lang-exts '(("julia" . "jl") ("emacs-lisp" . "el") ("C" . "c")))
        (org-src (concat "* Heading\n"
                         "#+begin_src julia\n"
                         "  println(\"Hello\")\n"
                         "#+end_src\n")))
    (with-temp-buffer
      (org-mode)
      (insert org-src)
      ;; Move point inside the source block body
      (goto-char (point-min))
      (search-forward "println")
      (should (equal (lpe-ng--get-babel-block-lang-ext) "jl")))))
;; test-lpe-ng--get-babel-block-lang-ext ends here

;; [[file:test.org::test-lpe-ng--src-block-create-filename-with-ext][test-lpe-ng--src-block-create-filename-with-ext]]
(ert-deftest test-lpe-ng--src-block-create-filename-with-ext ()
  "Test lpe-ng--src-block-create-filename-with-ext creates the correct filename."
  (let ((org-babel-tangle-lang-exts '(("julia" . "jl") ("emacs-lisp" . "el") ("C" . "c"))))
    ;; Test with explicit filename and extension
    (should (equal (lpe-ng--src-block-create-filename-with-ext "myfile" "el") "myfile.el"))
    (should (equal (lpe-ng--src-block-create-filename-with-ext "myfile" "jl") "myfile.jl"))
    (should (equal (lpe-ng--src-block-create-filename-with-ext "myfile" "c") "myfile.c"))))
;; test-lpe-ng--src-block-create-filename-with-ext ends here

;; [[file:test.org::test-lpe-ng-tangle-here][test-lpe-ng-tangle-here]]
(ert-deftest test-lpe-ng-tangle-here ()
  "Test lpe-ng-tangle-here generates the correct filename for tangling."
  (let ((org-babel-tangle-lang-exts '(("julia" . "jl") ("emacs-lisp" . "el") ("C" . "c"))))
    ;; Test with explicit filename and extension
    (should (equal (lpe-ng-tangle-here "myfile" "el") "myfile.el"))
    (should (equal (lpe-ng-tangle-here "myfile" "jl") "myfile.jl"))
    (should (equal (lpe-ng-tangle-here "myfile" "c") "myfile.c"))))
;; test-lpe-ng-tangle-here ends here

;; [[file:test.org::test-lpe-ng-tangle-to-test][test-lpe-ng-tangle-to-test]]
(ert-deftest test-lpe-ng-tangle-to-test ()
  "Test lpe-ng-tangle-to-test generates the correct filename for tangling into test/."
  (let ((org-babel-tangle-lang-exts '(("julia" . "jl") ("emacs-lisp" . "el") ("C" . "c"))))
    ;; Test with explicit filename and extension
    (should (string-match-p "/test/myfile\.el$" (lpe-ng-tangle-to-test "myfile" "el")))
    (should (string-match-p "/test/myfile\.jl$" (lpe-ng-tangle-to-test "myfile" "jl")))
    (should (string-match-p "/test/myfile\.c$" (lpe-ng-tangle-to-test "myfile" "c")))))
;; test-lpe-ng-tangle-to-test ends here

;; [[file:test.org::test-lpe-ng-to-generated][test-lpe-ng-to-generated]]
(ert-deftest test-lpe-ng-to-generated ()
    "Test lpe-ng-to-generated generates the correct filename for generated files."
    (when (string-equal (lpe-ng--project-name) "lpe-ng.el")
      (let* ((root (lpe-ng--project-root))
             (generated-dir (lpe-ng--generated-dir))
             (test-file (f-join root "test" "example.org"))
             (ext "png"))
        (with-temp-buffer
          (org-mode)
          (insert (concat "* Heading
"
                        "#+name: my-block
"
                        "#+begin_src emacs-lisp
"
                        "  (+ 1 1)
"
                        "#+end_src
"))
          (goto-char (point-min))
          (search-forward "+ 1 1")
          
          ;; Mock buffer-file-name and lpe-ng--get-babel-block-name
          (let ((original-buffer-file-name buffer-file-name)
                (original-lpe-ng--get-babel-block-name (symbol-function 'lpe-ng--get-babel-block-name)))
            (unwind-protect
                (progn
                  (setq buffer-file-name test-file)
                  ;; Mock lpe-ng--get-babel-block-name to return a fixed name
                  (fset 'lpe-ng--get-babel-block-name (lambda () "my-block"))
                  (let ((filename (lpe-ng-to-generated ext)))
                    (should (stringp filename))
                    (should (string-match-p "generated/test/example--my-block\.png$" filename))
                    (should (string-prefix-p generated-dir filename))))
              (setq buffer-file-name original-buffer-file-name)
              (fset 'lpe-ng--get-babel-block-name original-lpe-ng--get-babel-block-name)))))))
;; test-lpe-ng-to-generated ends here

;; [[file:test.org::test-lpe-ng-to-generated-rel][test-lpe-ng-to-generated-rel]]
(ert-deftest test-lpe-ng-to-generated-rel ()
    "Test lpe-ng-to-generated-rel generates the correct relative filename."
    (when (string-equal (lpe-ng--project-name) "lpe-ng.el")
      (let* ((root (lpe-ng--project-root))
             (test-file (f-join root "test" "example.org"))
             (ext "png"))
        (with-temp-buffer
          (org-mode)
          (insert (concat "* Heading
"
                        "#+name: my-block
"
                        "#+begin_src emacs-lisp
"
                        "  (+ 1 1)
"
                        "#+end_src
"))
          (goto-char (point-min))
          (search-forward "+ 1 1")
          
          ;; Mock buffer-file-name and lpe-ng--get-babel-block-name
          (let ((original-buffer-file-name buffer-file-name)
                (original-lpe-ng--get-babel-block-name (symbol-function 'lpe-ng--get-babel-block-name)))
            (unwind-protect
                (progn
                  (setq buffer-file-name test-file)
                  ;; Mock lpe-ng--get-babel-block-name to return a fixed name
                  (fset 'lpe-ng--get-babel-block-name (lambda () "my-block"))
                  (let ((filename (lpe-ng-to-generated-rel ext)))
                    (should (stringp filename))
                    (should (string-match-p "generated/test/example--my-block\.png$" filename))
                    (should (not (string-prefix-p "/" filename))))) ; Relative path should not start with /
              (setq buffer-file-name original-buffer-file-name)
              (fset 'lpe-ng--get-babel-block-name original-lpe-ng--get-babel-block-name)))))))
;; test-lpe-ng-to-generated-rel ends here

;; [[file:test.org::test-lpe-ng--subdir-mirror-path][test-lpe-ng--subdir-mirror-path]]
(ert-deftest test-lpe-ng--subdir-mirror-path ()
  "Test lpe-ng--subdir-mirror-path correctly mirrors paths."
  (when (string-equal (lpe-ng--project-name) "lpe-ng.el")
    (let ((root (lpe-ng--project-root))
          (test-dir (lpe-ng--test-dir)))
      ;; Test mirroring a file path into the test directory
      (let ((file-path (f-join root "src" "example.el"))
            (expected-path (f-join test-dir "src" "example.el")))
        (should (equal (lpe-ng--subdir-mirror-path test-dir file-path) expected-path)))
      
      ;; Test mirroring a file in the root directory
      (let ((file-path (f-join root "file.el"))
            (expected-path (f-join test-dir "file.el")))
        (should (equal (lpe-ng--subdir-mirror-path test-dir file-path) expected-path))))))
;; test-lpe-ng--subdir-mirror-path ends here

;; [[file:test.org::358517e9-4be8-4d63-83b0-90d640c2a3e5][358517e9-4be8-4d63-83b0-90d640c2a3e5]]
(ert-deftest test-lpe-ng--get-language-ext-lang-from-string ()
  "Test lpe-ng--get-language-ext-lang-from-string."
  (let ((org-babel-tangle-lang-exts '(("C" . "c") ("julia" . "jl") ("julia-vterm" . "jl"))))
    (should (equal (lpe-ng--get-language-ext-lang-from-string "C") "c"))
    (should (equal (lpe-ng--get-language-ext-lang-from-string "julia") "jl"))
    (should (equal (lpe-ng--get-language-ext-lang-from-string "julia-vterm") "jl"))))
;; 358517e9-4be8-4d63-83b0-90d640c2a3e5 ends here

;; [[file:test.org::d28621dd-1a1b-4c3a-9b7e-2e8a1f4d6c10][d28621dd-1a1b-4c3a-9b7e-2e8a1f4d6c10]]
(ert-deftest test-lpe-ng--get-babel-block-name ()
  "Test lpe-ng--get-babel-block-name returns the block name at point."
  (let ((org-src (concat "* Heading\n"
                         "#+name: my-block\n"
                         "#+begin_src emacs-lisp\n"
                         "  (+ 1 1)\n"
                         "#+end_src\n")))
    (with-temp-buffer
      (org-mode)
      (insert org-src)
      ;; Move point inside the source block body
      (goto-char (point-min))
      (search-forward "(+ 1 1)")
      (should (equal (lpe-ng--get-babel-block-name) "my-block"))
      ;; Outside any block there is no name
      (goto-char (point-min))
      (should (null (lpe-ng--get-babel-block-name)))))
  ;; A block without #+name has no name
  (let ((org-src (concat "* Heading\n"
                         "#+begin_src emacs-lisp\n"
                         "  (+ 1 1)\n"
                         "#+end_src\n")))
    (with-temp-buffer
      (org-mode)
      (insert org-src)
      (goto-char (point-min))
      (search-forward "(+ 1 1)")
      (should (null (lpe-ng--get-babel-block-name))))))
;; d28621dd-1a1b-4c3a-9b7e-2e8a1f4d6c10 ends here

;; [[file:test.org::538d262e-5c64-4724-9985-1f2de8be195b][538d262e-5c64-4724-9985-1f2de8be195b]]
(ert-deftest test-lpe-ng--org-entry-get ()
  "Test `lpe-ng--org-entry-get'."
  (let ((header "
* Emacs-Lisp
:PROPERTIES:
:CREATED:  Wed Jun  7 18:26:52 2023
:header-args:emacs-lisp: :results silent :tangle ../lpe-setup/setup.el :exports code :tangle-mode (identity #o644) :mkdirp yes :eval no-export :comments link
:ID:       c9b3ad91-e442-48c0-b28f-5a6eec868ac2
:END:
** =lpe-ng--org-entry-get=
:PROPERTIES:
:CREATED:  Thu Jan 18 17:42:44 2024
:END:
"))
    (with-temp-buffer
      (org-mode)
      (insert header)
      (should
       (equal (lpe-ng--org-entry-get "ID")
              "c9b3ad91-e442-48c0-b28f-5a6eec868ac2"))
      (should
       (equal (lpe-ng--org-entry-get "blabla")
              nil))
      (should
       (equal (lpe-ng--org-entry-get "header-args:emacs-lisp" :exports)
              "code")))))
;; 538d262e-5c64-4724-9985-1f2de8be195b ends here

;; [[file:test.org::6a1b2c3d-7e8f-4901-a2b3-c4d5e6f7a8b9][6a1b2c3d-7e8f-4901-a2b3-c4d5e6f7a8b9]]
(when (string-equal (lpe-ng--project-name) "lpe-ng.el")
  (ert-deftest test-lpe-ng--files-ext ()
    "Test lpe-ng--files-ext returns existing org files."
    (let ((files (lpe-ng--files-ext "org")))
      (should (listp files))
      (should (not (null files)))
      (dolist (f files)
	(should (file-exists-p f))
	(should (string-equal (f-ext f) "org"))
	(should (not (f-hidden-p f 'any))))))

  (ert-deftest test-lpe-ng--files-ext-exclude-path ()
    "Test lpe-ng--files-ext-exclude-path excludes lpe-setup/lpe-setup-local."
    (let ((org-files (lpe-ng--files-ext-exclude-path "org"))
	  (root (lpe-ng--project-root)))
      (should (listp org-files))
      (should (not (null org-files)))
      (dolist (f org-files)
	(should (file-exists-p f))
	(let ((rel (f-relative f root)))
	  ;; excluded prefixes must never appear as an ancestor
	  (should-not (cl-some (lambda (ex)
				 (or (f-equal-p ex (f-parent rel))
				     (f-ancestor-of-p ex (f-parent rel))))
			       lpe-ng-excluded-paths))))
      ;; Must not contain our own setup dirs
      (should-not (cl-some (lambda (f)
			     (string-match-p "/lpe-setup-local/" f))
			   org-files))))

  (ert-deftest test-lpe-ng--files-ext-exclude-path-custom-exclude ()
    "Test lpe-ng--files-ext-exclude-path honors a custom excluded-paths arg."
    (let ((all (lpe-ng--files-ext-exclude-path "org")))
      ;; Excluding everything but the project root keeps only root-level org files
      (let ((root-level (lpe-ng--files-ext-exclude-path "org" '("subdir" "test" "data"))))
	(should (listp root-level)))
      ;; Passing nil excluded-paths falls back to lpe-ng-excluded-paths
      (let ((default (lpe-ng--files-ext-exclude-path "org" nil)))
	(should (equal default all))))))
;; 6a1b2c3d-7e8f-4901-a2b3-c4d5e6f7a8b9 ends here

;; [[file:test.org::b1c2d3e4-5a6b-4c7d-8e9f-0a1b2c3d4e5f][b1c2d3e4-5a6b-4c7d-8e9f-0a1b2c3d4e5f]]
(ert-deftest test-lpe-ng-dir-functions ()
  "Test lpe-ng--generated-dir, lpe-ng--test-dir and lpe-ng--data-dir."
  (let ((root (lpe-ng--project-root)))
    (dolist (spec '((lpe-ng--generated-dir . "generated")
		    (lpe-ng--test-dir . "test")
		    (lpe-ng--data-dir . "data")))
      (let* ((fn (car spec))
	     (expected-subdir (cdr spec))
	     (dir (funcall fn)))
	(should (stringp dir))
	(should (string-prefix-p (file-name-as-directory root) dir))
	(should (string-suffix-p
		 (file-name-as-directory expected-subdir)
		 (file-name-as-directory dir)))))))
;; b1c2d3e4-5a6b-4c7d-8e9f-0a1b2c3d4e5f ends here

;; [[file:test.org::7a809af0-d716-428d-b2b5-6dc2e06e34d9][7a809af0-d716-428d-b2b5-6dc2e06e34d9]]
(ert-deftest test-lpe-ng-babel-execute-project-files ()
  "Test lpe-ng-babel-execute-project-files processes all Org files in the project."
  (when (string-equal (lpe-ng--project-name) "lpe-ng.el")
    (let ((org-files (lpe-ng--files-ext-exclude-path "org")))
      (should (listp org-files))
      (should (not (null org-files)))
      ;; Ensure all files exist and are Org files
      (dolist (f org-files)
        (should (file-exists-p f))
        (should (string-equal (f-ext f) "org")))
      
      ;; Mock the execution to avoid side effects
      (let ((executed-files '())
            (original-org-babel-execute-buffer (symbol-function 'org-babel-execute-buffer)))
        (unwind-protect
            (progn
              ;; Replace org-babel-execute-buffer with a mock that records executed files
              (fset 'org-babel-execute-buffer
                    (lambda (&optional _arg)
                      (push (buffer-file-name) executed-files)))
              
              ;; Execute the function
              (lpe-ng-babel-execute-project-files)
              
              ;; Verify all Org files were processed
              (should (equal (length executed-files) (length org-files)))
              
              ;; Verify all processed files are in the Org files list
              (dolist (f executed-files)
                (should (member f org-files))))
          ;; Restore the original function
          (fset 'org-babel-execute-buffer original-org-babel-execute-buffer))))))

(ert-deftest test-lpe-ng-babel-execute-project-files-no-project ()
  "Test lpe-ng-babel-execute-project-files errors when not in a project."
  (let ((original-lpe-ng--project-root (symbol-function 'lpe-ng--project-root)))
    (unwind-protect
        (progn
          ;; Mock lpe-ng--project-root to return nil (not in a project)
          (fset 'lpe-ng--project-root (lambda () nil))
          
          ;; Verify the function signals an error
          (should-error (lpe-ng-babel-execute-project-files)))
      ;; Restore the original function
      (fset 'lpe-ng--project-root original-lpe-ng--project-root))))
;; 7a809af0-d716-428d-b2b5-6dc2e06e34d9 ends here

;; [[file:test.org::4f6d8cd3-395c-40e9-98f0-3bd890923417][4f6d8cd3-395c-40e9-98f0-3bd890923417]]
(ert-deftest test-lpe-ng-run-test ()
  "Test lpe-ng-run-test executes the src block named 'test'."
  (with-temp-buffer
    (org-mode)
    (insert (concat "* Heading\n"
		    "#+name: test\n"
		    "#+begin_src emacs-lisp\n"
		    "  (+ 1 1)\n"
		    "#+end_src\n"))
    (goto-char (point-min))
    (search-forward "+ 1 1")
    
    ;; Mock org-babel-execute-src-block to record execution
    (let ((executed-p nil)
          (original-org-babel-execute-src-block (symbol-function 'org-babel-execute-src-block)))
      (unwind-protect
          (progn
            (fset 'org-babel-execute-src-block (lambda (&optional _arg) (setq executed-p t)))
            (lpe-ng-run-test)
            (should executed-p))
        (fset 'org-babel-execute-src-block original-org-babel-execute-src-block)))))

(ert-deftest test-lpe-ng-run-test-no-block ()
  "Test lpe-ng-run-test does nothing when no 'test' block exists."
  (with-temp-buffer
    (org-mode)
    (insert "* Heading\nSome text without a test block.")
    (goto-char (point-min))
    
    ;; Mock org-babel-execute-src-block to ensure it's not called
    (let ((executed-p nil)
          (original-org-babel-execute-src-block (symbol-function 'org-babel-execute-src-block)))
      (unwind-protect
          (progn
            (fset 'org-babel-execute-src-block (lambda (&optional _arg) (setq executed-p t)))
            (lpe-ng-run-test)
            (should-not executed-p))
        (fset 'org-babel-execute-src-block original-org-babel-execute-src-block)))))
;; 4f6d8cd3-395c-40e9-98f0-3bd890923417 ends here

;; [[file:test.org::76fcddda-7d4c-4154-8f37-220bae2e5384][76fcddda-7d4c-4154-8f37-220bae2e5384]]
(ert-deftest test-lpe-ng-run-test-project-files ()
  "Test lpe-ng-run-test-project-files runs all test blocks in the project."
  (when (string-equal (lpe-ng--project-name) "lpe-ng.el")
    (let ((org-files (lpe-ng--files-ext-exclude-path "org")))
      (should (listp org-files))
      (should (not (null org-files)))
      
      ;; Mock lpe-ng-run-test to record executed files
      (let ((executed-files '())
            (original-lpe-ng-run-test (symbol-function 'lpe-ng-run-test)))
        (unwind-protect
            (progn
              (fset 'lpe-ng-run-test
                    (lambda ()
                      (push (buffer-file-name) executed-files)))
              (lpe-ng-run-test-project-files)
              
              ;; Verify all Org files were processed
              (should (equal (length executed-files) (length org-files)))
              
              ;; Verify all processed files are in the Org files list
              (dolist (f executed-files)
                (should (member f org-files))))
          (fset 'lpe-ng-run-test original-lpe-ng-run-test))))))

(ert-deftest test-lpe-ng-run-test-project-files-no-project ()
  "Test lpe-ng-run-test-project-files errors when not in a project."
  (let ((original-lpe-ng--project-root (symbol-function 'lpe-ng--project-root)))
    (unwind-protect
        (progn
          ;; Mock lpe-ng--project-root to return nil (not in a project)
          (fset 'lpe-ng--project-root (lambda () nil))
          
          ;; Verify the function signals an error
          (should-error (lpe-ng-run-test-project-files)))
      ;; Restore the original function
      (fset 'lpe-ng--project-root original-lpe-ng--project-root))))
;; 76fcddda-7d4c-4154-8f37-220bae2e5384 ends here
