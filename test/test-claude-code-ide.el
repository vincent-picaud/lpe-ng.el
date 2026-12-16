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
                             "lpe_ng_revert_project_buffer"
                             "lpe_ng_list_unsaved_buffers"
                             "lpe_ng_kill_session_buffer"
                             "lpe_ng_tangle_project"
                             "lpe_ng_execute_named_block"
                             "lpe_ng_org_lint"
                             "lpe_ng_read_buffer"
                             "lpe_ng_read_julia_vterm_buffer"
                             "lpe_ng_list_snippets"
                             "lpe_ng_render_snippet"
                             "lpe_ng_new_uuids")))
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

(ert-deftest test-lpe-ng-claude-code-ide-tools-run-in-session-project ()
  "A declared tool runs in the project of the session, not of the current buffer."
  (let ((session-dir (file-name-as-directory (make-temp-file "lpe-ng-session-" t))))
    (unwind-protect
        (lpe-ng-test-with-mocked-claude-code-ide
          (lpe-ng-claude-code-ide-setup)
          (let* ((tool (cl-find "lpe_ng_list_snippets" claude-code-ide-mcp-server-tools
                                :key (lambda (slots) (plist-get slots :name))
                                :test #'equal))
                 (wrapped (plist-get tool :function))
                 (seen nil))
            (cl-letf (((symbol-function 'lpe-ng-claude-code-ide-list-snippets)
                       (lambda (&optional mode) (setq seen (list default-directory mode)) "ok")))
              ;; with a session context: its project directory
              (cl-letf (((symbol-function 'claude-code-ide-mcp-server-get-session-context)
                         (lambda (&optional _id) (list :project-dir session-dir))))
                (let ((default-directory temporary-file-directory))
                  (should (equal (funcall wrapped "org-mode") "ok"))
                  (should (equal seen (list session-dir "org-mode")))))
              ;; without a session context: the directory is left as it is
              (cl-letf (((symbol-function 'claude-code-ide-mcp-server-get-session-context)
                         (lambda (&optional _id) nil)))
                (let ((default-directory temporary-file-directory))
                  (funcall wrapped nil)
                  (should (equal seen (list temporary-file-directory nil))))))))
      (delete-directory session-dir t))))

(ert-deftest test-lpe-ng-claude-code-ide-tools-keep-the-directory-of-the-current-buffer ()
  "A tool called while its target file is the current buffer keeps the directory of that file.
Otherwise the relative file link of a result would be read from the project
root, then rewritten with one \"../\" too many."
  (lpe-ng-test-with-project root
    (make-directory (f-join root "sub"))
    (lpe-ng-test--write root "sub/a.org"
                        (concat "#+name: plot\n"
                                "#+begin_src emacs-lisp :results file\n"
                                "\"../generated/plot.png\"\n"
                                "#+end_src\n"))
    (let ((buffer (find-file-noselect (f-join root "sub/a.org")))
          (wrapped (lpe-ng-claude-code-ide--in-session
                    #'lpe-ng-claude-code-ide-execute-named-block)))
      (unwind-protect
          (cl-letf (((symbol-function 'claude-code-ide-mcp-server-get-session-context)
                     (lambda (&optional _id) (list :project-dir root))))
            (with-current-buffer buffer
              (funcall wrapped "sub/a.org" "plot")
              (should (string-match-p (regexp-quote "[[file:../generated/plot.png]]")
                                      (buffer-string)))
              (should (equal default-directory
                             (file-name-directory (buffer-file-name))))))
        (lpe-ng-test--discard-buffer buffer)))))
;; 2e375de2-5608-4965-b26c-ebb6303bf1ba ends here

;; [[file:test-claude-code-ide.org::b3092d12-cccd-4531-ae76-9ffc02b34b4c][b3092d12-cccd-4531-ae76-9ffc02b34b4c]]
(ert-deftest test-lpe-ng-claude-code-ide-declared-specs-project-arg ()
  "Every tool but list_snippets and new_uuids gets a last optional project argument."
  (should (equal lpe-ng-claude-code-ide--tools-without-project
                 '("lpe_ng_list_snippets" "lpe_ng_new_uuids")))
  (let ((plain (lpe-ng-claude-code-ide--tool-specs)))
    (cl-loop for spec in (lpe-ng-claude-code-ide--declared-specs)
             for original in plain
             for args = (plist-get spec :args)
             do (if (member (plist-get spec :name) lpe-ng-claude-code-ide--tools-without-project)
                    (should (equal args (plist-get original :args)))
                  (should (equal args (append (plist-get original :args)
                                              (list lpe-ng-claude-code-ide--project-arg))))
                  (should (plist-get (car (last args)) :optional))))))

(ert-deftest test-lpe-ng-claude-code-ide-tools-in-another-project ()
  "With project, a tool runs in that project; without it, an outside file is refused."
  (let* ((parent (file-name-as-directory (make-temp-file "lpe-ng-projects-" t)))
         (a (file-name-as-directory (f-join parent "a")))
         (b (file-name-as-directory (f-join parent "b"))))
    (make-directory a)
    (make-directory b)
    (make-directory (f-join b "sub"))
    (lpe-ng-test--write b "x.org" "* In b\n")
    (unwind-protect
        (cl-letf (((symbol-function 'project-current)
                   (lambda (&rest _)
                     (cl-loop for root in (list a b)
                              when (file-in-directory-p default-directory root)
                              return (cons 'transient root))))
                  ((symbol-function 'project-root) (lambda (project) (cdr project)))
                  ((symbol-function 'lpe-ng-claude-code-ide--session-directory)
                   (lambda () a)))
          (let* ((spec (cl-find "lpe_ng_read_buffer" (lpe-ng-claude-code-ide--declared-specs)
                                :key (lambda (s) (plist-get s :name)) :test #'equal))
                 (tool (plist-get spec :function))
                 (buffer (find-file-noselect (f-join b "x.org"))))
            (unwind-protect
                (let ((default-directory temporary-file-directory))
                  ;; the session project a: x.org is not there, b/x.org is outside
                  (should (string-prefix-p (concat "No buffer visits " a "x.org")
                                           (funcall tool "x.org" nil nil)))
                  (should-error (funcall tool (f-join b "x.org") nil nil) :type 'user-error)
                  ;; the project b, by its root
                  (should (string-match-p "In b" (funcall tool "x.org" nil b)))
                  (should (string-match-p "In b" (funcall tool "x.org" nil (directory-file-name b))))
                  ;; an empty project is the session project
                  (should (string-prefix-p (concat "No buffer visits " a "x.org")
                                           (funcall tool "x.org" nil "")))
                  ;; not the root of a project, or no such directory
                  (should-error (funcall tool "x.org" nil (f-join b "sub")) :type 'user-error)
                  (should-error (funcall tool "x.org" nil parent) :type 'user-error)
                  (should-error (funcall tool "x.org" nil (f-join parent "none")) :type 'user-error))
              (kill-buffer buffer))))
      (delete-directory parent t))))
;; b3092d12-cccd-4531-ae76-9ffc02b34b4c ends here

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
(ert-deftest test-lpe-ng-claude-code-ide-save-project-buffers-one-file ()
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
                                    (lpe-ng-claude-code-ide-save-project-buffers "a.org")))
            (should-not (buffer-modified-p buf))
            (should (string-match-p "Changed" (f-read (f-join root "a.org"))))
            (should (buffer-modified-p other))
            (should-not (string-match-p "Kept" (f-read (f-join root "b.org"))))
            (should (string-match-p "No modified buffer"
                                    (lpe-ng-claude-code-ide-save-project-buffers "a.org")))
            (should (string-match-p "No buffer visits"
                                    (lpe-ng-claude-code-ide-save-project-buffers "c.org"))))
        (with-current-buffer other (set-buffer-modified-p nil))
        (kill-buffer buf)
        (kill-buffer other)))))

(ert-deftest test-lpe-ng-claude-code-ide-save-new-file ()
  "The buffer of a file that does not exist yet is saved."
  (lpe-ng-test-with-project root
    (let ((buf (find-file-noselect (f-join root "new.org"))))
      (unwind-protect
          (progn
            (with-current-buffer buf (insert "* New\n"))
            (should (string-match-p "Saved"
                                    (lpe-ng-claude-code-ide-save-project-buffers "new.org")))
            (should (equal (f-read-text (f-join root "new.org")) "* New\n")))
        (lpe-ng-test--discard-buffer buf)))))

(ert-deftest test-lpe-ng-claude-code-ide-save-refuses-stale-file ()
  "A buffer whose file changed on disk is not saved, with or without file."
  (lpe-ng-test-with-project root
    (let* ((file (lpe-ng-test--write root "a.org" "* Title\n"))
           (buf (find-file-noselect file)))
      (unwind-protect
          (progn
            (with-current-buffer buf (goto-char (point-max)) (insert "mine\n"))
            (lpe-ng-test--change-on-disk file "* Written outside Emacs\n")
            (should-error (lpe-ng-claude-code-ide-save-project-buffers "a.org")
                          :type 'user-error)
            (should-error (lpe-ng-claude-code-ide-save-project-buffers)
                          :type 'user-error)
            (should (buffer-modified-p buf))
            (should (equal (f-read-text file) "* Written outside Emacs\n")))
        (lpe-ng-test--discard-buffer buf)))))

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

;; [[file:test-claude-code-ide.org::7c1e4a9d-2b58-4f63-8d0e-6a3b9c5f1e28][7c1e4a9d-2b58-4f63-8d0e-6a3b9c5f1e28]]
(ert-deftest test-lpe-ng-claude-code-ide-list-unsaved-buffers ()
  "Only the modified buffers of the project are listed, and nothing is saved."
  (lpe-ng-test-with-project root
    (lpe-ng-test--write root "a.org" "* Title\n")
    (lpe-ng-test--write root "b.org" "* Other\n")
    (let ((buf (find-file-noselect (f-join root "a.org")))
          (other (find-file-noselect (f-join root "b.org"))))
      (unwind-protect
          (progn
            (should (string-match-p "No unsaved buffer in"
                                    (lpe-ng-claude-code-ide-list-unsaved-buffers)))
            (with-current-buffer buf
              (goto-char (point-max))
              (insert "Changed\n"))
            (should (equal (lpe-ng-claude-code-ide-list-unsaved-buffers)
                           "1 unsaved buffer(s): a.org"))
            (should (buffer-modified-p buf))
            (should-not (string-match-p "Changed" (f-read (f-join root "a.org"))))
            (with-current-buffer other
              (goto-char (point-max))
              (insert "Changed\n"))
            ;; the order of the files follows `buffer-list': not checked
            (let ((answer (lpe-ng-claude-code-ide-list-unsaved-buffers)))
              (should (string-prefix-p "2 unsaved buffer(s): " answer))
              (should (string-match-p "a\\.org" answer))
              (should (string-match-p "b\\.org" answer))))
        (kill-buffer buf)
        (kill-buffer other)))))
;; 7c1e4a9d-2b58-4f63-8d0e-6a3b9c5f1e28 ends here

;; [[file:test-claude-code-ide.org::7e9f1ec4-3d10-4b16-8cb8-619f4029b69d][7e9f1ec4-3d10-4b16-8cb8-619f4029b69d]]
(ert-deftest test-lpe-ng-claude-code-ide-kill-session-buffer ()
  "An unmodified buffer is killed; a modified one needs confirm, then is saved and killed."
  (lpe-ng-test-with-project root
    (lpe-ng-test--write root "a.org" "* Title\n")
    (lpe-ng-test--write root "b.org" "* Other\n")
    (let ((buf (find-file-noselect (f-join root "a.org")))
          (other (find-file-noselect (f-join root "b.org"))))
      (unwind-protect
          (progn
            ;; unmodified: killed, the file is unchanged
            (should (string-match-p "^Killed"
                                    (lpe-ng-claude-code-ide-kill-session-buffer "a.org")))
            (should-not (buffer-live-p buf))
            (should (equal (f-read-text (f-join root "a.org")) "* Title\n"))
            ;; modified: refused without confirm, the buffer and the file are kept
            (with-current-buffer other
              (goto-char (point-max))
              (insert "Changed\n"))
            (should-error (lpe-ng-claude-code-ide-kill-session-buffer "b.org")
                          :type 'user-error)
            (should-error (lpe-ng-claude-code-ide-kill-session-buffer "b.org" nil :json-false)
                          :type 'user-error)
            (should (buffer-live-p other))
            (should (equal (f-read-text (f-join root "b.org")) "* Other\n"))
            ;; modified, confirmed: saved, then killed
            (should (string-match-p "^Saved and killed"
                                    (lpe-ng-claude-code-ide-kill-session-buffer "b.org" nil t)))
            (should-not (buffer-live-p other))
            (should (equal (f-read-text (f-join root "b.org")) "* Other\nChanged\n"))
            ;; no buffer left
            (should (string-match-p "No buffer visits"
                                    (lpe-ng-claude-code-ide-kill-session-buffer "a.org")))
            (should (string-match-p "No buffer visits"
                                    (lpe-ng-claude-code-ide-kill-session-buffer "c.org"))))
        (lpe-ng-test--discard-buffer buf)
        (lpe-ng-test--discard-buffer other)))))

(ert-deftest test-lpe-ng-claude-code-ide-kill-session-buffer-refused ()
  "A pending result, or a modified buffer whose file changed on disk, is kept."
  (lpe-ng-test-with-project root
    (let* ((pending (lpe-ng-test--write root "p.org"
                                        "#+RESULTS: blk\n: Executing... abcd1234\n"))
           (stale (lpe-ng-test--write root "s.org" "* Title\n"))
           (pending-buf (find-file-noselect pending))
           (stale-buf (find-file-noselect stale)))
      (unwind-protect
          (progn
            (should-error (lpe-ng-claude-code-ide-kill-session-buffer "p.org")
                          :type 'user-error)
            (should (buffer-live-p pending-buf))
            (with-current-buffer stale-buf (goto-char (point-max)) (insert "mine\n"))
            (lpe-ng-test--change-on-disk stale "* Written outside Emacs\n")
            (should-error (lpe-ng-claude-code-ide-kill-session-buffer "s.org" nil t)
                          :type 'user-error)
            (should (buffer-live-p stale-buf))
            (should (buffer-modified-p stale-buf))
            (should (equal (f-read-text stale) "* Written outside Emacs\n"))
            ;; exactly one of file and buffer
            (should-error (lpe-ng-claude-code-ide-kill-session-buffer)
                          :type 'user-error)
            (should-error (lpe-ng-claude-code-ide-kill-session-buffer "s.org" "*scratch*")
                          :type 'user-error))
        (lpe-ng-test--discard-buffer pending-buf)
        (lpe-ng-test--discard-buffer stale-buf)))))

(defvar claude-code-ide--session)

(ert-deftest test-lpe-ng-claude-code-ide-kill-session-buffer-by-name ()
  "Any buffer is killed by its name, with its process, without a question.
A buffer asking to be saved needs confirm; a Claude Code terminal is kept."
  (lpe-ng-test-with-project root
    (let ((terminal (generate-new-buffer "*lpe-ng-test-terminal*"))
          (notes (generate-new-buffer "*lpe-ng-test-notes*"))
          (claude (generate-new-buffer "*lpe-ng-test-claude*")))
      (unwind-protect
          (let ((process (start-process "lpe-ng-test-process" terminal "sleep" "60")))
            ;; a modified terminal with a live process: killed, process stopped
            (with-current-buffer terminal (insert "julia> 1 + 1\n"))
            (should (process-query-on-exit-flag process))
            (should (string-match-p "^Killed buffer \\*lpe-ng-test-terminal\\* and stopped its process"
                                    (lpe-ng-claude-code-ide-kill-session-buffer
                                     nil "*lpe-ng-test-terminal*")))
            (should-not (buffer-live-p terminal))
            ;; the process gets SIGHUP; its status is updated asynchronously
            (with-timeout (5 nil)
              (while (process-live-p process)
                (accept-process-output process 0.05)))
            (should-not (process-live-p process))
            ;; no such buffer
            (should (string-match-p "No buffer named"
                                    (lpe-ng-claude-code-ide-kill-session-buffer
                                     nil "*lpe-ng-test-terminal*")))
            ;; a buffer asking to be saved: refused without confirm
            (with-current-buffer notes
              (setq-local buffer-offer-save t)
              (insert "draft\n"))
            (should-error (lpe-ng-claude-code-ide-kill-session-buffer nil "*lpe-ng-test-notes*")
                          :type 'user-error)
            (should (buffer-live-p notes))
            (should (string-match-p "^Killed buffer"
                                    (lpe-ng-claude-code-ide-kill-session-buffer
                                     nil "*lpe-ng-test-notes*" t)))
            (should-not (buffer-live-p notes))
            ;; the terminal of a Claude Code session: refused, even with confirm
            (with-current-buffer claude (setq-local claude-code-ide--session 'session))
            (should-error (lpe-ng-claude-code-ide-kill-session-buffer nil "*lpe-ng-test-claude*" t)
                          :type 'user-error)
            (should (buffer-live-p claude)))
        (dolist (buffer (list terminal notes claude))
          (when (buffer-live-p buffer)
            (when-let ((process (get-buffer-process buffer)))
              (set-process-query-on-exit-flag process nil))
            (with-current-buffer buffer (set-buffer-modified-p nil))
            (kill-buffer buffer)))))))
;; 7e9f1ec4-3d10-4b16-8cb8-619f4029b69d ends here

;; [[file:test-claude-code-ide.org::3b8f6d10-c47e-4a92-85d1-f02e9a7b6c34][3b8f6d10-c47e-4a92-85d1-f02e9a7b6c34]]
(defun lpe-ng-test--discard-buffer (buffer)
  "Kill BUFFER if it is live, without saving it."
  (when (buffer-live-p buffer)
    (with-current-buffer buffer (set-buffer-modified-p nil))
    (kill-buffer buffer)))

(defun lpe-ng-test--change-on-disk (file content)
  "Write CONTENT to FILE behind Emacs, with a later modification time."
  (let ((write-region-inhibit-fsync t))
    (write-region content nil file nil 'silent))
  (set-file-times file (time-add (current-time) 10)))

(defun org-babel-execute:lpe-ng-test-async (_body _params)
  "Return the placeholder of an asynchronous session block, as ob-julia-vterm does."
  "Executing... abcd1234")

(defconst lpe-ng-test--async-block
  (concat "#+name: blk\n"
          "#+begin_src lpe-ng-test-async\n"
          "  1\n"
          "#+end_src\n")
  "A named block of the fake asynchronous language.")

(ert-deftest test-lpe-ng-claude-code-ide-pending-result-keeps-buffer ()
  "A pending asynchronous result is not saved, and its buffer is not killed."
  (lpe-ng-test-with-project root
    (let ((file (lpe-ng-test--write root "a.org" lpe-ng-test--async-block)))
      (should (string-match-p "(not saved: asynchronous result.*\nResult:\nExecuting\\.\\.\\. abcd1234"
                              (lpe-ng-claude-code-ide-execute-named-block "a.org" "blk")))
      (let ((buffer (find-buffer-visiting file)))
        (should buffer)
        (should (buffer-modified-p buffer))
        (should (string-match-p ": Executing\\.\\.\\. abcd1234"
                                (with-current-buffer buffer (buffer-string))))
        (should (equal (f-read-text file) lpe-ng-test--async-block))
        (lpe-ng-test--discard-buffer buffer)))))

(ert-deftest test-lpe-ng-claude-code-ide-outside-project ()
  "A file outside the project is refused by every tool taking a file."
  (lpe-ng-test-with-project root
    (let ((outside (make-temp-file "lpe-ng-outside" nil ".org" lpe-ng-test--named-block)))
      (unwind-protect
          (progn
            (dolist (call (list (lambda () (lpe-ng-claude-code-ide-execute-named-block outside "blk"))
                                (lambda () (lpe-ng-claude-code-ide-tangle-project outside))
                                (lambda () (lpe-ng-claude-code-ide-read-buffer outside))
                                (lambda () (lpe-ng-claude-code-ide-read-julia-vterm-buffer outside))
                                (lambda () (lpe-ng-claude-code-ide-save-project-buffers outside))
                                (lambda () (lpe-ng-claude-code-ide-revert-project-buffer outside t))
                                (lambda () (lpe-ng-claude-code-ide-render-snippet "org-mode/<C_sh" "../x.org"))))
              (should-error (funcall call) :type 'user-error))
            (should (equal (f-read-text outside) lpe-ng-test--named-block)))
        (delete-file outside)))))

(ert-deftest test-lpe-ng-claude-code-ide-eval-header-refused ()
  "A block that :eval forbids, or that would ask the user, is refused."
  (lpe-ng-test-with-project root
    (dolist (eval '("no" "never" "query"))
      (lpe-ng-test--write root "a.org"
                          (format "#+name: blk\n#+begin_src emacs-lisp :eval %s\n  (+ 1 2)\n#+end_src\n"
                                  eval))
      (should-error (lpe-ng-claude-code-ide-execute-named-block "a.org" "blk")
                    :type 'user-error)
      (should-not (string-match-p "RESULTS" (f-read-text (f-join root "a.org")))))
    ;; no-export is evaluated outside an export
    (lpe-ng-test--write root "b.org"
                        "#+name: blk\n#+begin_src emacs-lisp :eval no-export\n  (+ 1 2)\n#+end_src\n")
    (should (string-match-p "Result:\n3\\'"
                            (lpe-ng-claude-code-ide-execute-named-block "b.org" "blk")))))

(ert-deftest test-lpe-ng-claude-code-ide-execute-keeps-point-and-narrowing ()
  "A block outside the narrowing is found; point and narrowing are kept."
  (lpe-ng-test-with-project root
    (let* ((file (lpe-ng-test--write root "a.org"
                                     (concat "* A\nfirst\n* B\n" lpe-ng-test--named-block)))
           (buffer (find-file-noselect file)))
      (unwind-protect
          (with-current-buffer buffer
            (goto-char (point-min))
            (org-narrow-to-subtree)
            (forward-line 1)
            (let ((position (point))
                  (narrowed (cons (point-min) (point-max))))
              (should (string-match-p "Result:\n3\\'"
                                      (lpe-ng-claude-code-ide-execute-named-block "a.org" "blk")))
              (should (= (point) position))
              (should (equal (cons (point-min) (point-max)) narrowed))
              (should (string-match-p "#\\+RESULTS: blk\n: 3" (f-read-text file)))
              (should (string-match-p "first"
                                      (lpe-ng-claude-code-ide-read-buffer "a.org")))
              (should (string-match-p "RESULTS: blk"
                                      (lpe-ng-claude-code-ide-read-buffer "a.org")))))
        (lpe-ng-test--discard-buffer buffer)))))

(ert-deftest test-lpe-ng-claude-code-ide-stale-buffer ()
  "An unmodified buffer whose file changed on disk is reloaded; a modified one is refused."
  (lpe-ng-test-with-project root
    (let* ((file (lpe-ng-test--write root "a.org" "* Old\n"))
           (buffer (find-file-noselect file))
           (new (concat "* New\n" lpe-ng-test--named-block)))
      (unwind-protect
          (progn
            (lpe-ng-test--change-on-disk file new)
            (should (string-match-p "Result:\n3\\'"
                                    (lpe-ng-claude-code-ide-execute-named-block "a.org" "blk")))
            ;; the block came from the new content, reloaded before the run
            (should (string-prefix-p "* New\n" (f-read-text file)))
            (should (string-match-p "#\\+RESULTS: blk\n: 3" (f-read-text file)))
            ;; modified buffer, file changed on disk: refused, nothing written
            (with-current-buffer buffer (goto-char (point-max)) (insert "mine\n"))
            (lpe-ng-test--change-on-disk file new)
            (should-error (lpe-ng-claude-code-ide-execute-named-block "a.org" "blk")
                          :type 'user-error)
            (should (equal (f-read-text file) new))
            (should (buffer-modified-p buffer))
            ;; reading the Julia session does not refuse, and changes nothing
            (should (string-match-p "No julia-vterm buffer"
                                    (lpe-ng-claude-code-ide-read-julia-vterm-buffer "a.org")))
            (should (buffer-modified-p buffer)))
        (lpe-ng-test--discard-buffer buffer)))))

(ert-deftest test-lpe-ng-claude-code-ide-execute-modified-buffer ()
  "In a modified buffer, the result reaches the buffer only; the changes and point are kept."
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
                     "(not saved: the buffer had unsaved changes, which are kept)\\.\nResult:\n3\\'"
                     (lpe-ng-claude-code-ide-execute-named-block "a.org" "blk")))
            (with-current-buffer buffer
              (should (string-match-p "unsaved" (buffer-string)))
              (should (string-match-p "#\\+RESULTS: blk\n: 3" (buffer-string)))
              ;; point stays at the end of the buffer, not on the block
              (should (= (point) (point-max))))
            (should (buffer-modified-p buffer))
            (should (equal (f-read-text file) lpe-ng-test--named-block))
            (should-error (lpe-ng-claude-code-ide-execute-named-block "a.org" "missing")
                          :type 'user-error))
        (lpe-ng-test--discard-buffer buffer)))))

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
    (should (string-match-p "Tangled 1 file(s) from 1 Org file(s)"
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
    (should (string-match-p "Tangled 1 file(s) from .*b\\.org\\'"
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
      (should (string-match-p "(saved)\\.\nResult:\n3\\'"
                              (lpe-ng-claude-code-ide-execute-named-block "a.org" "blk")))
      (should (string-match-p "#\\+RESULTS: blk\n: 3" (f-read-text file)))
      (should-not (find-buffer-visiting file))
      ;; the same result again: the buffer is saved again, or left unmodified
      (should (string-match-p "(\\(saved\\|nothing to save\\))\\.\nResult:\n3\\'"
                              (lpe-ng-claude-code-ide-execute-named-block "a.org" "blk")))
      (should-not (find-buffer-visiting file))
      (should-error (lpe-ng-claude-code-ide-execute-named-block "a.org" "missing")
                    :type 'user-error)
      (should-error (lpe-ng-claude-code-ide-execute-named-block "missing.org" "blk")
                    :type 'user-error))))

(ert-deftest test-lpe-ng-claude-code-ide-refuses-unsaved-changes ()
  "A modified buffer of the project is neither saved nor tangled."
  (lpe-ng-test-with-project root
    (let* ((file (lpe-ng-test--write root "a.org" lpe-ng-test--named-block))
           (buffer (find-file-noselect file)))
      (with-current-buffer buffer
        (goto-char (point-max))
        (insert "unsaved\n"))
      (dolist (call (list #'lpe-ng-claude-code-ide-tangle-project
                          (lambda () (lpe-ng-claude-code-ide-tangle-project "a.org"))))
        (should-error (funcall call) :type 'user-error))
      (should (buffer-modified-p buffer))
      (should (equal (f-read-text file) lpe-ng-test--named-block))
      (with-current-buffer buffer (set-buffer-modified-p nil)))))
;; ee8dc1b5-4462-4396-896d-c341f7c07c8d ends here

;; [[file:test-claude-code-ide.org::0b7f3c52-9d1e-4a6b-8e2f-5c4d3a2b1f60][0b7f3c52-9d1e-4a6b-8e2f-5c4d3a2b1f60]]
(ert-deftest test-lpe-ng-claude-code-ide-org-lint ()
  "An issue is reported with its file, a clean file is reported clean, and no buffer is left."
  (lpe-ng-test-with-project root
    (let ((bad (lpe-ng-test--write root "bad.org"
                                   "#+begin_src\n  (+ 1 1)\n#+end_src\n"))
          (good (lpe-ng-test--write root "good.org" "* Title\n\nText.\n")))
      (should (string-match-p "org-lint issue(s) in .*bad\\.org:\n.*:1: "
                              (lpe-ng-claude-code-ide-org-lint "bad.org")))
      (should (string-match-p "\\`No org-lint issue in .*good\\.org\\.\\'"
                              (lpe-ng-claude-code-ide-org-lint "good.org")))
      (should-not (find-buffer-visiting bad))
      (should-not (find-buffer-visiting good)))))

(ert-deftest test-lpe-ng-claude-code-ide-org-lint-refuses-unsaved ()
  "A buffer with unsaved changes is refused, and it is left as it is."
  (lpe-ng-test-with-project root
    (let* ((file (lpe-ng-test--write root "a.org" "* Title\n"))
           (buffer (find-file-noselect file)))
      (unwind-protect
          (progn
            (with-current-buffer buffer
              (goto-char (point-max))
              (insert "more\n"))
            (should-error (lpe-ng-claude-code-ide-org-lint "a.org")
                          :type 'user-error)
            (should (buffer-modified-p buffer))
            (should (equal (f-read-text file) "* Title\n")))
        (when (buffer-live-p buffer)
          (with-current-buffer buffer (set-buffer-modified-p nil))
          (kill-buffer buffer))))))

(ert-deftest test-lpe-ng-claude-code-ide-org-lint-project ()
  "Without FILE, every Org file of the project is checked."
  (lpe-ng-test-with-project root
    (lpe-ng-test--write root "bad.org" "#+begin_src\n  (+ 1 1)\n#+end_src\n")
    (lpe-ng-test--write root "good.org" "* Title\n")
    (let ((report (lpe-ng-claude-code-ide-org-lint)))
      (should (string-match-p "org-lint issue(s) in .*bad\\.org:" report))
      (should (string-match-p "No org-lint issue in .*good\\.org\\." report)))))
;; 0b7f3c52-9d1e-4a6b-8e2f-5c4d3a2b1f60 ends here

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

(ert-deftest test-lpe-ng-claude-code-ide-emacs-lisp-page ()
  "An emacs-lisp page with one test tangles a package and its ERT tests.
The package file and the test file start with their lexical-binding
cookie, and the test file loads the package and defines the test."
  (lpe-ng-test-with-project root
    (let* ((target (lpe-ng-test--abs root '("test/sub/foo-tests.el")))
           (page (lpe-ng-claude-code-ide-render-snippet "<P_el" "sub/foo.org"))
           (test (lpe-ng-claude-code-ide-render-snippet "<CT_el" "sub/foo.org"))
           (run (lpe-ng-claude-code-ide-render-snippet "<CRT_el" "sub/foo.org"))
           (test-file-expr "(lpe-ng-tangle-to-test (concat (f-no-ext (buffer-file-name)) \"-tests\") \"el\")"))
      ;; the test file name is computed by the same expression everywhere
      ;; two occurrences in the page: the test header and the run block
      (should (= (length (split-string page (regexp-quote test-file-expr))) 3))
      (should (string-match-p (regexp-quote test-file-expr) test))
      (should (string-match-p (regexp-quote test-file-expr) run))
      (should (string-match-p "^#\\+title: foo\\.el$" page))
      (should (string-match-p "(ert-deftest test-foo- ()" test))
      ;; the test goes after the test header, before the run block
      (lpe-ng-test--write
       root "sub/foo.org"
       (replace-regexp-in-string "^\\*\\* Run tests$"
                                 (concat (string-trim-right test) "\n\n** Run tests")
                                 page t t))
      (should (= (lpe-ng-tangle-project-files) 2))
      (let ((package (f-join root "sub/foo.el"))
            (tests (car target)))
        (should (f-exists-p package))
        (should (f-exists-p tests))
        (dolist (file (list package tests))
          (should (string-match-p "\\`;;; [^\n]*-\\*- lexical-binding: t -\\*-\n"
                                  (f-read-text file))))
        (unwind-protect
            (let ((load-path (cons (f-join root "sub") load-path)))
              (load tests nil t)
              (should (featurep 'foo))
              (should (ert-test-boundp 'test-foo-)))
          (when (ert-test-boundp 'test-foo-)
            (ert-delete-test 'test-foo-))
          (when (featurep 'foo)
            (unload-feature 'foo t)))))))

(ert-deftest test-lpe-ng-claude-code-ide-render-snippet-choices ()
  "The choices of a snippet are answered without prompting the user."
  (lpe-ng-test-with-project root
    (cl-letf (((symbol-function 'completing-read)
               (lambda (&rest _) (error "The user was prompted"))))
      (let ((default (lpe-ng-claude-code-ide-render-snippet "<CG_dot" "a.org"))
            (svg (lpe-ng-claude-code-ide-render-snippet "<CG_dot" "a.org" ["svg"]))
            (png (lpe-ng-claude-code-ide-render-snippet "<CG_dot" "a.org" '("png")))
            (string (lpe-ng-claude-code-ide-render-snippet "<CG_dot" "a.org" "svg")))
        ;; first option by default; the field and its mirror get the answer
        (should (string-match-p ":file (lpe-ng-to-generated-rel \"png\")" default))
        (should (string-match-p ":file (lpe-ng-to-generated-rel \"svg\")" svg))
        (should (string-match-p ":file (lpe-ng-to-generated-rel \"png\")" png))
        (should (string-match-p ":file (lpe-ng-to-generated-rel \"svg\")" string))
        (should-not (string-match-p "png" svg)))
      ;; no answer at all: [] and JSON null
      (should (lpe-ng-claude-code-ide-render-snippet "<C_julia" "a.org" []))
      (should (lpe-ng-claude-code-ide-render-snippet "<C_julia" "a.org" :null))
      ;; invalid, left over, or non-string answers
      (should-error (lpe-ng-claude-code-ide-render-snippet "<CG_dot" "a.org" ["pdf"])
                    :type 'user-error)
      (should-error (lpe-ng-claude-code-ide-render-snippet "<CG_dot" "a.org" ["svg" "png"])
                    :type 'user-error)
      (should-error (lpe-ng-claude-code-ide-render-snippet "<C_julia" "a.org" ["svg"])
                    :type 'user-error)
      (should-error (lpe-ng-claude-code-ide-render-snippet "<CG_dot" "a.org" [1])
                    :type 'user-error))
    ;; a snippet that enters the minibuffer is stopped: entering it is
    ;; simulated, since batch mode reads stdin without a minibuffer
    (let ((lpe-ng--snippets-dir (f-join root "snippets")))
      (make-directory (f-join lpe-ng--snippets-dir "org-mode") t)
      (f-write-text "# -*- mode: snippet -*-\n# key: <Q\n# name: question\n# --\nA `(progn (run-hooks 'minibuffer-setup-hook) \"x\")`\n"
                    'utf-8 (f-join lpe-ng--snippets-dir "org-mode" "<Q"))
      (should (equal (cadr (should-error (lpe-ng-claude-code-ide-render-snippet "<Q" "a.org")
                                         :type 'user-error))
                     "The snippet reads from the minibuffer: it cannot be rendered without the user")))))
;; c896d9e1-2b70-4a8f-92a1-0771e89f4e4a ends here

;; [[file:test-claude-code-ide.org::95c38a87-80ff-4e43-b672-275a7f54e7a8][95c38a87-80ff-4e43-b672-275a7f54e7a8]]
(ert-deftest test-lpe-ng-claude-code-ide-render-page-snippets ()
  "Every page snippet starts with a new ID; <P has no property line."
  (lpe-ng-test-with-project root
    (let ((drawer (concat "\\`:PROPERTIES:\n:ID:       "
                          "[0-9a-f]\\{8\\}-[0-9a-f]\\{4\\}-[0-9a-f]\\{4\\}-[0-9a-f]\\{4\\}-[0-9a-f]\\{12\\}"
                          "\n:END:\n#\\+title: ")))
      (dolist (name '("<P" "<P_C" "<P_C++" "<P_el" "<P_julia" "<P_julia-vterm"
                      "<P_python" "<P_R"))
        (let ((page (lpe-ng-claude-code-ide-render-snippet
                     (concat "org-mode/" name) "README.org")))
          (should (string-match-p drawer page))
          (should (string-match-p "^\\* References$" page))
          ;; Org reads the ID of the file
          (with-temp-buffer
            (insert page)
            (let ((org-mode-hook nil))
              (org-mode))
            (should (org-entry-get (point-min) "ID"))))))
    (let ((page (lpe-ng-claude-code-ide-render-snippet "org-mode/<P" "README.org")))
      (should (string-match-p "^#\\+title: README$" page))
      (should-not (string-match-p "^#\\+property:" page)))))

(ert-deftest test-lpe-ng-claude-code-ide-render-cpp-snippets ()
  "The C++ page, property and block snippets use the cpp and hpp extensions."
  (lpe-ng-test-with-project root
    (let ((page (lpe-ng-claude-code-ide-render-snippet "<P_C++" "sub/foo.org"))
          (src-line "^#\\+property: header-args:C\\+\\+_src :tangle (lpe-ng-tangle-here nil \"cpp\")")
          (header-line "^#\\+property: header-args:C\\+\\+_header :tangle (lpe-ng-tangle-here nil \"hpp\")"))
      (should (string-match-p "^#\\+title: foo\\.cpp$" page))
      (should (string-match-p src-line page))
      (should (string-match-p header-line page))
      (should (string-match-p src-line (lpe-ng-claude-code-ide-render-snippet "<p_C++_src" "a.org")))
      (should (string-match-p header-line (lpe-ng-claude-code-ide-render-snippet "<p_C++_header" "a.org")))
      (should (string-match-p "^#\\+begin_src C\\+\\+_src$"
                              (lpe-ng-claude-code-ide-render-snippet "<C_C++_src" "a.org")))
      (should (string-match-p "^#\\+begin_src C\\+\\+_header\n *#pragma once$"
                              (lpe-ng-claude-code-ide-render-snippet "<C_C++_header" "a.org"))))))
;; 95c38a87-80ff-4e43-b672-275a7f54e7a8 ends here

;; [[file:test-claude-code-ide.org::59a217d5-e6fc-4cb1-8593-9f0be9dfd78e][59a217d5-e6fc-4cb1-8593-9f0be9dfd78e]]
(ert-deftest test-lpe-ng-claude-code-ide-new-uuids ()
  "New UUIDs are distinct, one per line; COUNT is checked."
  (let ((uuid "[0-9a-f]\\{8\\}-[0-9a-f]\\{4\\}-[0-9a-f]\\{4\\}-[0-9a-f]\\{4\\}-[0-9a-f]\\{12\\}"))
    ;; one by default, also for JSON null
    (should (string-match-p (concat "\\`" uuid "\\'") (lpe-ng-claude-code-ide-new-uuids)))
    (should (string-match-p (concat "\\`" uuid "\\'") (lpe-ng-claude-code-ide-new-uuids :null)))
    ;; several, distinct; a whole float is accepted
    (let ((uuids (split-string (lpe-ng-claude-code-ide-new-uuids 5) "\n")))
      (should (= (length uuids) 5))
      (should (= (length (delete-dups (copy-sequence uuids))) 5))
      (dolist (u uuids)
        (should (string-match-p (concat "\\`" uuid "\\'") u))))
    (should (= (length (split-string (lpe-ng-claude-code-ide-new-uuids 3.0) "\n")) 3))
    (should (= (length (split-string (lpe-ng-claude-code-ide-new-uuids
                                      lpe-ng-claude-code-ide--max-uuids)
                                     "\n"))
               lpe-ng-claude-code-ide--max-uuids))
    ;; out of range or not a whole number
    (dolist (bad (list 0 -1 2.5 "3" (1+ lpe-ng-claude-code-ide--max-uuids)))
      (should-error (lpe-ng-claude-code-ide-new-uuids bad) :type 'user-error))))
;; 59a217d5-e6fc-4cb1-8593-9f0be9dfd78e ends here
