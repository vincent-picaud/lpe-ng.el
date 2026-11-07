;;; test-claude-code-ide.el --- Tests for lpe-ng-claude-code-ide -*- lexical-binding: t -*-

(require 'ert)
(require 'cl-lib)
(require 'f)
(require 'lpe-ng)
(require 'lpe-ng-claude-code-ide)

(unless (fboundp 'lpe-ng-test--write)
  (error "Load test/test.el before test/test-claude-code-ide.el (see the Makefile)"))

;; [[file:test-claude-code-ide.org::85e9ed42-ea65-4732-917b-f5cb674ca280][85e9ed42-ea65-4732-917b-f5cb674ca280]]
(ert-deftest test-lpe-ng-claude-code-ide-no-hard-dependency ()
  "Loading lpe-ng and the module does not load claude-code-ide.
Without claude-code-ide, the setup signals a user error."
  (skip-unless (not (locate-library "claude-code-ide")))
  (should (featurep 'lpe-ng-claude-code-ide))
  (should-not (featurep 'claude-code-ide))
  (should-error (lpe-ng-claude-code-ide-setup) :type 'user-error)
  (should-not (featurep 'claude-code-ide)))
;; 85e9ed42-ea65-4732-917b-f5cb674ca280 ends here

;; [[file:test-claude-code-ide.org::2e375de2-5608-4965-b26c-ebb6303bf1ba][2e375de2-5608-4965-b26c-ebb6303bf1ba]]
(defvar claude-code-ide-mcp-server-tools)

(defmacro lpe-ng-test-with-mocked-claude-code-ide (&rest body)
  "Run BODY as if claude-code-ide was loaded, with a mocked make-tool.
The feature is pushed on `features' and removed afterwards: a `let'
binding of `features' is not seen by `require'."
  (declare (indent 0))
  `(let ((claude-code-ide-mcp-server-tools (list (list :name "other_tool"))))
     (push 'claude-code-ide features)
     (unwind-protect
         (cl-letf (((symbol-function 'claude-code-ide-make-tool)
                    (lambda (&rest slots)
                      (push slots claude-code-ide-mcp-server-tools)
                      slots)))
           ,@body)
       (setq features (delq 'claude-code-ide features)))))

(ert-deftest test-lpe-ng-claude-code-ide-setup ()
  "The twelve tools are declared once, with consistent arities."
  (lpe-ng-test-with-mocked-claude-code-ide
    (let ((names (lpe-ng-claude-code-ide-setup)))
      (should (equal names '("lpe_ng_save_project_buffers"
                             "lpe_ng_save_project_buffer"
                             "lpe_ng_revert_project_buffer"
                             "lpe_ng_tangle_project"
                             "lpe_ng_execute_named_block"
                             "lpe_ng_execute_named_block_unsaved"
                             "lpe_ng_read_buffer"
                             "lpe_ng_read_julia_vterm_buffer"
                             "lpe_ng_execute_project_blocks"
                             "lpe_ng_publish_project"
                             "lpe_ng_list_snippets"
                             "lpe_ng_render_snippet")))
      ;; a second call does not duplicate the tools, and keeps the others
      (lpe-ng-claude-code-ide-setup)
      (should (= (length claude-code-ide-mcp-server-tools) 13))
      (should (member (list :name "other_tool") claude-code-ide-mcp-server-tools))
      (dolist (spec (lpe-ng-claude-code-ide--tool-specs))
        (let* ((args (plist-get spec :args))
               (n-required (cl-count-if-not (lambda (a) (plist-get a :optional)) args))
               (arity (func-arity (plist-get spec :function))))
          (should (stringp (plist-get spec :description)))
          (should (= (car arity) n-required))
          (should (equal (cdr arity) (length args))))))))
;; 2e375de2-5608-4965-b26c-ebb6303bf1ba ends here

;; [[file:test-claude-code-ide.org::9d3e7a52-1b6c-4f08-8e2a-5c7b0d4f6e13][9d3e7a52-1b6c-4f08-8e2a-5c7b0d4f6e13]]
(ert-deftest test-lpe-ng-claude-code-ide-save-project-buffers ()
  "The modified buffer of the project is saved, and a second call finds none."
  (lpe-ng-test-with-project root
    (lpe-ng-test--write root "a.org" "* Title\n")
    (let ((buf (find-file-noselect (f-join root "a.org"))))
      (unwind-protect
          (progn
            (with-current-buffer buf
              (goto-char (point-max))
              (insert "Changed\n"))
            (should (string-match-p "Saved 1 buffer(s)"
                                    (lpe-ng-claude-code-ide-save-project-buffers)))
            (should-not (buffer-modified-p buf))
            (should (string-match-p "Changed" (f-read (f-join root "a.org"))))
            (should (string-match-p "No modified buffer in"
                                    (lpe-ng-claude-code-ide-save-project-buffers))))
        (kill-buffer buf)))))
;; 9d3e7a52-1b6c-4f08-8e2a-5c7b0d4f6e13 ends here

;; [[file:test-claude-code-ide.org::5f0b7c2e-9a14-4d68-a3e1-8c2d6b9f0e57][5f0b7c2e-9a14-4d68-a3e1-8c2d6b9f0e57]]
(ert-deftest test-lpe-ng-claude-code-ide-save-project-buffer ()
  "Only the buffer of the given file is saved; the other buffer stays modified."
  (lpe-ng-test-with-project root
    (lpe-ng-test--write root "a.org" "* Title\n")
    (lpe-ng-test--write root "b.org" "* Other\n")
    (let ((buf (find-file-noselect (f-join root "a.org")))
          (other (find-file-noselect (f-join root "b.org"))))
      (unwind-protect
          (progn
            (with-current-buffer buf
              (goto-char (point-max))
              (insert "Changed\n"))
            (with-current-buffer other
              (goto-char (point-max))
              (insert "Kept\n"))
            (should (string-match-p "Saved"
                                    (lpe-ng-claude-code-ide-save-project-buffer "a.org")))
            (should-not (buffer-modified-p buf))
            (should (string-match-p "Changed" (f-read (f-join root "a.org"))))
            (should (buffer-modified-p other))
            (should-not (string-match-p "Kept" (f-read (f-join root "b.org"))))
            (should (string-match-p "No modified buffer"
                                    (lpe-ng-claude-code-ide-save-project-buffer "a.org"))))
        (with-current-buffer other (set-buffer-modified-p nil))
        (kill-buffer buf)
        (kill-buffer other)))))

(ert-deftest test-lpe-ng-claude-code-ide-revert-project-buffer ()
  "Unsaved changes are discarded only when discard is true (JSON true)."
  (lpe-ng-test-with-project root
    (lpe-ng-test--write root "a.org" "* Title\n")
    (let ((buf (find-file-noselect (f-join root "a.org"))))
      (unwind-protect
          (progn
            (with-current-buffer buf
              (goto-char (point-max))
              (insert "Changed\n"))
            ;; discard absent or false: refused, buffer untouched
            (should-error (lpe-ng-claude-code-ide-revert-project-buffer "a.org" nil)
                          :type 'user-error)
            (should-error (lpe-ng-claude-code-ide-revert-project-buffer "a.org" :json-false)
                          :type 'user-error)
            (should (buffer-modified-p buf))
            ;; discard true: buffer reloaded from the file, which is unchanged
            (should (string-match-p "Reverted"
                                    (lpe-ng-claude-code-ide-revert-project-buffer "a.org" t)))
            (should-not (buffer-modified-p buf))
            (should-not (string-match-p "Changed" (with-current-buffer buf (buffer-string))))
            (should-not (string-match-p "Changed" (f-read (f-join root "a.org")))))
        (kill-buffer buf)))))
;; 5f0b7c2e-9a14-4d68-a3e1-8c2d6b9f0e57 ends here

;; [[file:test-claude-code-ide.org::3b8f6d10-c47e-4a92-85d1-f02e9a7b6c34][3b8f6d10-c47e-4a92-85d1-f02e9a7b6c34]]
(defun lpe-ng-test--discard-buffer (buffer)
  "Kill BUFFER if it is live, without saving it."
  (when (buffer-live-p buffer)
    (with-current-buffer buffer (set-buffer-modified-p nil))
    (kill-buffer buffer)))

(ert-deftest test-lpe-ng-claude-code-ide-execute-named-block-unsaved ()
  "The result reaches the buffer only; the unsaved changes and point are kept."
  (lpe-ng-test-with-project root
    (let* ((file (lpe-ng-test--write root "a.org" lpe-ng-test--named-block))
           (buffer (find-file-noselect file)))
      (unwind-protect
          (progn
            (with-current-buffer buffer
              (goto-char (point-max))
              (insert "unsaved\n")
              (goto-char (point-max)))
            (should (string-match-p
                     "without saving\\.\nResult:\n3\\'"
                     (lpe-ng-claude-code-ide-execute-named-block-unsaved "a.org" "blk")))
            (with-current-buffer buffer
              (should (string-match-p "unsaved" (buffer-string)))
              (should (string-match-p "#\\+RESULTS: blk\n: 3" (buffer-string)))
              ;; point stays at the end of the buffer, not on the block
              (should (= (point) (point-max))))
            (should (buffer-modified-p buffer))
            (should (equal (f-read-text file) lpe-ng-test--named-block))
            (should-error (lpe-ng-claude-code-ide-execute-named-block-unsaved "a.org" "missing")
                          :type 'user-error)
            (should-error (lpe-ng-claude-code-ide-execute-named-block-unsaved "missing.org" "blk")
                          :type 'user-error))
        (lpe-ng-test--discard-buffer buffer)))))

(ert-deftest test-lpe-ng-claude-code-ide-execute-unsaved-keeps-new-buffer ()
  "A buffer opened by the tool stays open, since it holds the only result."
  (lpe-ng-test-with-project root
    (let ((file (lpe-ng-test--write root "a.org" lpe-ng-test--named-block)))
      (lpe-ng-claude-code-ide-execute-named-block-unsaved "a.org" "blk")
      (let ((buffer (find-buffer-visiting file)))
        (unwind-protect
            (progn
              (should buffer)
              (should (buffer-modified-p buffer))
              (should (equal (f-read-text file) lpe-ng-test--named-block))
              (let ((answer (lpe-ng-claude-code-ide-read-buffer "a.org")))
                (should (string-match-p "(unsaved changes):" answer))
                (should (string-match-p "#\\+RESULTS: blk\n: 3" answer))))
          (lpe-ng-test--discard-buffer buffer))))))

(ert-deftest test-lpe-ng-claude-code-ide-read-buffer ()
  "The text of the buffer is returned, not the file, and nothing changes."
  (lpe-ng-test-with-project root
    (let* ((file (lpe-ng-test--write root "a.org" "one\ntwo\nthree\n"))
           (buffer nil))
      (should (string-match-p "\\`No buffer visits .*a\\.org"
                              (lpe-ng-claude-code-ide-read-buffer "a.org")))
      (should-not (find-buffer-visiting file))
      (setq buffer (find-file-noselect file))
      (unwind-protect
          (progn
            (should (string-match-p "(no unsaved changes):\none\ntwo\nthree\n\\'"
                                    (lpe-ng-claude-code-ide-read-buffer "a.org")))
            (with-current-buffer buffer
              (goto-char (point-max))
              (insert "four\n"))
            (should (string-match-p "(unsaved changes):\none\ntwo\nthree\nfour\n\\'"
                                    (lpe-ng-claude-code-ide-read-buffer "a.org")))
            (should (string-match-p "(unsaved changes):\nthree\nfour\\'"
                                    (lpe-ng-claude-code-ide-read-buffer "a.org" 2)))
            (should (string-match-p ":\none\ntwo\nthree\nfour\\'"
                                    (lpe-ng-claude-code-ide-read-buffer "a.org" 100)))
            (should-error (lpe-ng-claude-code-ide-read-buffer "a.org" 0)
                          :type 'user-error)
            (should (buffer-modified-p buffer))
            (should (equal (f-read-text file) "one\ntwo\nthree\n")))
        (lpe-ng-test--discard-buffer buffer)))))

(ert-deftest test-lpe-ng-claude-code-ide-read-julia-vterm-buffer ()
  "The terminal of the session of the file is found, as for the popup."
  (lpe-ng-test-with-project root
    (let ((file (lpe-ng-test--write
                 root "a.org"
                 "#+property: header-args:julia-vterm :session sess\n\n* Title\n"))
          (terminal (get-buffer-create "*julia:sess*")))
      (unwind-protect
          (progn
            (with-current-buffer terminal
              (dotimes (i 50) (insert (format "line %d\n" i)))
              (insert "\n\n"))
            (let ((answer (lpe-ng-claude-code-ide-read-julia-vterm-buffer "a.org")))
              (should (string-match-p "\\`Buffer \\*julia:sess\\*:\nline 10\n" answer))
              (should (string-match-p "\nline 49\\'" answer)))
            (should (string-match-p ":\nline 48\nline 49\\'"
                                    (lpe-ng-claude-code-ide-read-julia-vterm-buffer "a.org" 2)))
            ;; the Org buffer opened to read the session is closed again
            (should-not (find-buffer-visiting file))
            ;; a modified Org buffer is accepted, and left as it is
            (let ((buffer (find-file-noselect file)))
              (unwind-protect
                  (progn
                    (with-current-buffer buffer
                      (goto-char (point-max))
                      (insert "unsaved\n"))
                    (should (string-match-p
                             "line 49"
                             (lpe-ng-claude-code-ide-read-julia-vterm-buffer "a.org")))
                    (should (buffer-modified-p buffer)))
                (lpe-ng-test--discard-buffer buffer))))
        (kill-buffer terminal))
      (should (string-match-p "\\`No julia-vterm buffer for .*a\\.org"
                              (lpe-ng-claude-code-ide-read-julia-vterm-buffer "a.org"))))))

(ert-deftest test-lpe-ng-claude-code-ide-read-julia-vterm-block-session ()
  "With a block name, the session of that block is read; without, the one of the file."
  (lpe-ng-test-with-project root
    (lpe-ng-test--write root "a.org"
                        (concat "#+property: header-args:julia-vterm :session from_file\n\n"
                                "#+name: own\n"
                                "#+begin_src julia-vterm :session from_block\n"
                                "  1\n"
                                "#+end_src\n"))
    (let ((from-file (get-buffer-create "*julia:from_file*"))
          (from-block (get-buffer-create "*julia:from_block*")))
      (unwind-protect
          (progn
            (should (string-match-p "\\`Buffer \\*julia:from_file\\*"
                                    (lpe-ng-claude-code-ide-read-julia-vterm-buffer "a.org")))
            (should (string-match-p "\\`Buffer \\*julia:from_block\\*"
                                    (lpe-ng-claude-code-ide-read-julia-vterm-buffer "a.org" nil "own")))
            (should-error (lpe-ng-claude-code-ide-read-julia-vterm-buffer "a.org" nil "missing")
                          :type 'user-error))
        (kill-buffer from-file)
        (kill-buffer from-block)))))

(ert-deftest test-lpe-ng-claude-code-ide-read-julia-vterm-session-forms ()
  "Without :session, the session is main; a Lisp :session is evaluated in the file."
  (lpe-ng-test-with-project root
    (lpe-ng-test--write root "plain.org" "* Title\n")
    (lpe-ng-test--write root "lisp.org"
                        (concat "#+property: header-args:julia-vterm "
                                ":session (f-base (buffer-file-name))\n\n* Title\n"))
    (let ((main (get-buffer-create "*julia:main*"))
          (named (get-buffer-create "*julia:lisp*")))
      (unwind-protect
          (progn
            (should (string-match-p "\\`Buffer \\*julia:main\\*"
                                    (lpe-ng-claude-code-ide-read-julia-vterm-buffer "plain.org")))
            (should (string-match-p "\\`Buffer \\*julia:lisp\\*"
                                    (lpe-ng-claude-code-ide-read-julia-vterm-buffer "lisp.org"))))
        (kill-buffer main)
        (kill-buffer named)))))
;; 3b8f6d10-c47e-4a92-85d1-f02e9a7b6c34 ends here

;; [[file:test-claude-code-ide.org::ee8dc1b5-4462-4396-896d-c341f7c07c8d][ee8dc1b5-4462-4396-896d-c341f7c07c8d]]
(defconst lpe-ng-test--named-block
  (concat "#+name: blk\n"
          "#+begin_src emacs-lisp :results value\n"
          "  (+ 1 2)\n"
          "#+end_src\n")
  "A named block whose result is 3.")

(ert-deftest test-lpe-ng-claude-code-ide-tangle-project ()
  "The project is tangled, and no buffer is left open."
  (lpe-ng-test-with-project root
    (lpe-ng-test--write root "a.org"
                        (concat "#+begin_src emacs-lisp :tangle out.el :comments no\n"
                                "  (+ 1 1)\n"
                                "#+end_src\n"))
    (should (string-match-p "Tangled 1 block(s) from 1 Org file(s)"
                            (lpe-ng-claude-code-ide-tangle-project)))
    (should (f-exists-p (f-join root "out.el")))
    (should-not (find-buffer-visiting (f-join root "a.org")))))

(ert-deftest test-lpe-ng-claude-code-ide-tangle-one-file ()
  "Only the given Org file is tangled, and its buffer is closed."
  (lpe-ng-test-with-project root
    (lpe-ng-test--write root "a.org"
                        (concat "#+begin_src emacs-lisp :tangle out_a.el :comments no\n"
                                "  (+ 1 1)\n"
                                "#+end_src\n"))
    (lpe-ng-test--write root "b.org"
                        (concat "#+begin_src emacs-lisp :tangle out_b.el :comments no\n"
                                "  (+ 2 2)\n"
                                "#+end_src\n"))
    (should (string-match-p "Tangled 1 block(s) from .*b\\.org\\'"
                            (lpe-ng-claude-code-ide-tangle-project "b.org")))
    (should (f-exists-p (f-join root "out_b.el")))
    (should-not (f-exists-p (f-join root "out_a.el")))
    (should-not (find-buffer-visiting (f-join root "b.org")))
    (should-error (lpe-ng-claude-code-ide-tangle-project "missing.org")
                  :type 'user-error)
    (lpe-ng-test--write root "c.el" "(+ 3 3)\n")
    (should-error (lpe-ng-claude-code-ide-tangle-project "c.el")
                  :type 'user-error)))

(ert-deftest test-lpe-ng-claude-code-ide-execute-named-block ()
  "The named block is executed, its result returned and saved."
  (lpe-ng-test-with-project root
    (let ((file (lpe-ng-test--write root "a.org" lpe-ng-test--named-block)))
      (should (string-match-p "Result:\n3\\'"
                              (lpe-ng-claude-code-ide-execute-named-block "a.org" "blk")))
      (should (string-match-p "#\\+RESULTS: blk\n: 3" (f-read-text file)))
      (should-not (find-buffer-visiting file))
      (should-error (lpe-ng-claude-code-ide-execute-named-block "a.org" "missing")
                    :type 'user-error)
      (should-error (lpe-ng-claude-code-ide-execute-named-block "missing.org" "blk")
                    :type 'user-error))))

(ert-deftest test-lpe-ng-claude-code-ide-execute-project-blocks ()
  "All blocks are executed, results are skipped, buffers are closed."
  (lpe-ng-test-with-project root
    (let ((file (lpe-ng-test--write root "a.org" lpe-ng-test--wrapped-block)))
      ;; the result, inserted as a wrapped source block, is skipped
      (should (string-match-p "\\`1 block(s) executed successfully, 0 block(s) with errors, 1 block(s) skipped\\'"
                              (lpe-ng-claude-code-ide-execute-project-blocks)))
      ;; and still skipped on a second run
      (should (string-match-p "1 block(s) skipped"
                              (lpe-ng-claude-code-ide-execute-project-blocks)))
      (should-not (find-buffer-visiting file)))
    (lpe-ng-test--write root "bad.org"
                        "#+begin_src no-such-language\n  1\n#+end_src\n")
    (should (string-match-p "1 block(s) with errors.*\nError .*bad.org"
                            (lpe-ng-claude-code-ide-execute-project-blocks)))))

(ert-deftest test-lpe-ng-claude-code-ide-refuses-unsaved-changes ()
  "A modified buffer of the project is neither saved nor executed."
  (lpe-ng-test-with-project root
    (let* ((file (lpe-ng-test--write root "a.org" lpe-ng-test--named-block))
           (buffer (find-file-noselect file)))
      (with-current-buffer buffer
        (goto-char (point-max))
        (insert "unsaved\n"))
      (dolist (call (list #'lpe-ng-claude-code-ide-tangle-project
                          (lambda () (lpe-ng-claude-code-ide-tangle-project "a.org"))
                          #'lpe-ng-claude-code-ide-execute-project-blocks
                          #'lpe-ng-claude-code-ide-publish-project
                          (lambda () (lpe-ng-claude-code-ide-execute-named-block "a.org" "blk"))))
        (should-error (funcall call) :type 'user-error))
      (should (buffer-modified-p buffer))
      (should (equal (f-read-text file) lpe-ng-test--named-block))
      (with-current-buffer buffer (set-buffer-modified-p nil)))))

(ert-deftest test-lpe-ng-claude-code-ide-publish-project ()
  "The JSON boolean force is converted before calling the publisher."
  (lpe-ng-test-with-project root
    (let (calls)
      (cl-letf (((symbol-function 'lpe-ng-publish-project)
                 (lambda (&optional force) (push force calls))))
        (should (string-match-p "index.html\\'" (lpe-ng-claude-code-ide-publish-project)))
        (lpe-ng-claude-code-ide-publish-project :json-false)
        (lpe-ng-claude-code-ide-publish-project t))
      (should (equal (nreverse calls) '(nil nil t))))))
;; ee8dc1b5-4462-4396-896d-c341f7c07c8d ends here

;; [[file:test-claude-code-ide.org::c896d9e1-2b70-4a8f-92a1-0771e89f4e4a][c896d9e1-2b70-4a8f-92a1-0771e89f4e4a]]
(ert-deftest test-lpe-ng-claude-code-ide-list-snippets ()
  "The snippets are listed with their key and name, and can be filtered."
  (let ((all (lpe-ng-claude-code-ide-list-snippets))
        (org (lpe-ng-claude-code-ide-list-snippets "org-mode")))
    (should (string-match-p "^org-mode/<C_julia\tkey: <C\tname: julia$" all))
    (should (string-match-p "^emacs-lisp/lpeblock\t" all))
    (should-not (string-match-p "emacs-lisp/" org))
    (should (string-match-p "\\`No snippet found" (lpe-ng-claude-code-ide-list-snippets "no-mode")))))

(ert-deftest test-lpe-ng-claude-code-ide-render-snippet ()
  "A snippet is expanded for the target file, which is left untouched."
  (lpe-ng-test-with-project root
    (let ((block (lpe-ng-claude-code-ide-render-snippet "<C_julia" "a.org"))
          (page (lpe-ng-claude-code-ide-render-snippet "org-mode/<P_julia" "sub/foo.org")))
      ;; fresh uuid name, empty $0 field
      (should (string-match-p
               "\\`#\\+name: [0-9a-f]\\{8\\}-[0-9a-f]\\{4\\}-[0-9a-f]\\{4\\}-[0-9a-f]\\{4\\}-[0-9a-f]\\{12\\}\n#\\+begin_src julia\n *\n#\\+end_src"
               block))
      ;; names computed for the target file, which does not exist
      (should (string-match-p "^#\\+title: foo\\.jl$" page))
      (should (string-match-p ":tangle (lpe-ng-tangle-here nil \"jl\")" page))
      (should-not (f-exists-p (f-join root "a.org")))
      (should-not (f-exists-p (f-join root "sub/foo.org")))
      (should-not (find-buffer-visiting (f-join root "a.org")))
      ;; field default text is kept
      (should (string-match-p "\\`#\\+name: block-name\n"
                              (lpe-ng-claude-code-ide-render-snippet "lpeblock" "a.el")))
      (should-error (lpe-ng-claude-code-ide-render-snippet "no-such-snippet" "a.org")
                    :type 'user-error))))
;; c896d9e1-2b70-4a8f-92a1-0771e89f4e4a ends here
