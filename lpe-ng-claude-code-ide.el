;;; lpe-ng-claude-code-ide.el --- Optional Claude Code tools for lpe-ng -*- lexical-binding: t; buffer-read-only: t -*-

;; Copyright (C) 2026  Vincent Picaud

;; Author: Vincent Picaud <picaud.vincent@gmail.com>
;; Version: 0.0.0
;; Package-Requires: ((emacs "28.1") (lpe-ng "0.0.0"))
;; Keywords: convenience tools
;; URL: https://github.com/vincent-picaud/lpe-ng.el

;;; Commentary:
;; Read-only file, tangled from lpe-ng-claude-code-ide.org.
;;
;; OPTIONAL MODULE.  lpe-ng does NOT require claude-code-ide:
;; - lpe-ng.el never loads this file;
;; - this file does not load claude-code-ide when it is loaded;
;; - claude-code-ide is only required, softly, by
;;   `lpe-ng-claude-code-ide-setup', which signals a user error when
;;   claude-code-ide is not installed.
;; claude-code-ide is therefore not listed in Package-Requires.

;;; Code:
(require 'lpe-ng)
(require 'cl-lib)
(require 'subr-x)
(require 'ob-core)

;; Defined by the optional package claude-code-ide, which is NOT loaded
;; here: these declarations only silence the byte-compiler.
(declare-function claude-code-ide-make-tool "claude-code-ide" (&rest slots))
(defvar claude-code-ide-mcp-server-tools)

;; [[file:lpe-ng-claude-code-ide.org::4d0a8fb1-8df2-476a-ab0b-450e5163159a][4d0a8fb1-8df2-476a-ab0b-450e5163159a]]
(defun lpe-ng-claude-code-ide--root ()
  "Return the root of the current project, or signal a user error."
  (or (lpe-ng-project-root)
      (user-error "Not in a project: %s" default-directory)))

(defun lpe-ng-claude-code-ide--expand (file &optional may-not-exist)
  "Return FILE as an absolute path, FILE being relative to the project root.
An absolute FILE is kept as is. Signal a user error if FILE is outside the
project, or if it does not exist, unless MAY-NOT-EXIST is non-nil."
  (let* ((root (lpe-ng-claude-code-ide--root))
         (path (expand-file-name file root)))
    (unless (file-in-directory-p path root)
      (user-error "Outside the project %s: %s" root path))
    (unless (or may-not-exist (file-exists-p path))
      (user-error "No such file: %s" path))
    path))
;; 4d0a8fb1-8df2-476a-ab0b-450e5163159a ends here

;; [[file:lpe-ng-claude-code-ide.org::2ccf81c8-688c-4f9b-8004-fb1e93050a82][2ccf81c8-688c-4f9b-8004-fb1e93050a82]]
(defconst lpe-ng-claude-code-ide--pending-result-regexp
  "^[ \t]*: Executing\\.\\.\\. "
  "Regexp of the placeholder an asynchronous session block leaves as result.")

(defun lpe-ng-claude-code-ide--pending-result-p (buffer)
  "Return non-nil if BUFFER holds the placeholder of an asynchronous result."
  (with-current-buffer buffer
    (save-excursion
      (save-restriction
        (widen)
        (goto-char (point-min))
        (re-search-forward lpe-ng-claude-code-ide--pending-result-regexp nil t)))))

(defun lpe-ng-claude-code-ide--killable-p (buffer)
  "Return non-nil if a tool may kill BUFFER, which it opened itself.
BUFFER is kept when it has unsaved changes or a pending result."
  (not (or (buffer-modified-p buffer)
           (lpe-ng-claude-code-ide--pending-result-p buffer))))

(defun lpe-ng-claude-code-ide--refresh-stale-buffer (buffer)
  "Reload BUFFER if its file changed on disk and BUFFER is not modified.
Signal a user error if the file changed on disk and BUFFER is modified."
  (let ((file (buffer-file-name buffer)))
    (when (and file (file-exists-p file)
               (not (verify-visited-file-modtime buffer)))
      (when (buffer-modified-p buffer)
        (user-error "%s changed on disk and its buffer has unsaved changes: ask the user to save or revert it first"
                    file))
      (with-current-buffer buffer
        (revert-buffer t t t)))))

(defun lpe-ng-claude-code-ide--check-no-modified-buffers (root)
  "Signal a user error if a buffer visiting a file below ROOT is modified.
The buffers below ROOT whose file changed on disk are reloaded."
  (let ((modified (cl-loop for buffer in (buffer-list)
                           when (and (buffer-modified-p buffer)
                                     (lpe-ng--buffer-in-project-p root buffer))
                           collect (buffer-file-name buffer))))
    (when modified
      (user-error "Unsaved changes in %s: ask the user to save or revert them first"
                  (string-join modified ", ")))
    (dolist (buffer (buffer-list))
      (when (lpe-ng--buffer-in-project-p root buffer)
        (lpe-ng-claude-code-ide--refresh-stale-buffer buffer)))))

(defun lpe-ng-claude-code-ide--kill-new-buffers (buffers-before)
  "Kill the killable file buffers that are not in BUFFERS-BEFORE."
  (dolist (buffer (buffer-list))
    (when (and (buffer-file-name buffer)
               (not (memq buffer buffers-before))
               (lpe-ng-claude-code-ide--killable-p buffer))
      (kill-buffer buffer))))

(cl-defun lpe-ng-claude-code-ide--call-in-file-buffer (path function &key refuse-modified read-only)
  "Call FUNCTION in a buffer visiting PATH, and return its value.
FUNCTION takes no argument. The buffer is widened during the call;
point and narrowing are restored afterwards. Unless READ-ONLY, a
buffer already visiting PATH is reloaded first if its file changed on
disk (see
`lpe-ng-claude-code-ide--refresh-stale-buffer'); READ-ONLY is for a
FUNCTION that changes nothing. With REFUSE-MODIFIED, signal a user error
if that buffer has unsaved changes. A buffer opened here is killed
afterwards if it is killable (see `lpe-ng-claude-code-ide--killable-p')."
  (let* ((was-open (find-buffer-visiting path))
         (buffer (or was-open (find-file-noselect path))))
    (when was-open
      (when (and refuse-modified (buffer-modified-p was-open))
        (user-error "Unsaved changes in %s: ask the user to save or revert them first"
                    path))
      (unless read-only
        (lpe-ng-claude-code-ide--refresh-stale-buffer was-open)))
    (unwind-protect
        (with-current-buffer buffer
          (save-excursion
            (save-restriction
              (widen)
              (funcall function))))
      (when (and (not was-open)
                 (buffer-live-p buffer)
                 (lpe-ng-claude-code-ide--killable-p buffer))
        (kill-buffer buffer)))))
;; 2ccf81c8-688c-4f9b-8004-fb1e93050a82 ends here

;; [[file:lpe-ng-claude-code-ide.org::b2b4333c-1057-43cd-9af0-0cc38ee382bd][b2b4333c-1057-43cd-9af0-0cc38ee382bd]]
(defun lpe-ng-claude-code-ide--json-true-p (value)
  "Return non-nil if the JSON boolean VALUE is true.
nil, :json-false and :false are false."
  (and value (not (memq value '(:json-false :false)))))
;; b2b4333c-1057-43cd-9af0-0cc38ee382bd ends here

;; [[file:lpe-ng-claude-code-ide.org::6b1f0c3e-8a2d-4e7b-9c5f-3d2a1e0b7f41][6b1f0c3e-8a2d-4e7b-9c5f-3d2a1e0b7f41]]
(defun lpe-ng-claude-code-ide--check-not-stale (buffers)
  "Signal a user error if the file of one of BUFFERS changed on disk."
  (let ((stale (cl-loop for buffer in buffers
                        for file = (buffer-file-name buffer)
                        when (and file (file-exists-p file)
                                  (not (verify-visited-file-modtime buffer)))
                        collect file)))
    (when stale
      (user-error "Changed on disk since visited, not saved: %s; ask the user what to keep"
                  (string-join stale ", ")))))

(defun lpe-ng-claude-code-ide-save-project-buffers (&optional file)
  "Save the modified buffers of the current project, and return a summary.
With FILE (relative to the project root, or absolute), save only the
buffer visiting FILE; a FILE without buffer, or with an unmodified
buffer, is left alone. Without FILE, save all the modified buffers
visiting files below the project root. Saving is done without asking;
refuse if the file of a buffer to save changed on disk."
  (let ((root (lpe-ng-claude-code-ide--root)))
    (if (and (stringp file) (not (string-empty-p file)))
        (let* ((path (lpe-ng-claude-code-ide--expand file t))
               (buffer (find-buffer-visiting path)))
          (cond ((or (null buffer) (not (lpe-ng--buffer-in-project-p root buffer)))
                 (format "No buffer visits %s: nothing to save" path))
                ((not (buffer-modified-p buffer))
                 (format "No modified buffer for %s" path))
                (t (lpe-ng-claude-code-ide--check-not-stale (list buffer))
                   (with-current-buffer buffer (save-buffer))
                   (format "Saved %s" path))))
      (let ((modified (cl-loop for buffer in (buffer-list)
                               when (and (buffer-modified-p buffer)
                                         (lpe-ng--buffer-in-project-p root buffer))
                               collect buffer)))
        (lpe-ng-claude-code-ide--check-not-stale modified)
        (save-some-buffers t (lambda () (lpe-ng--buffer-in-project-p root)))
        (if modified
            (format "Saved %d buffer(s): %s"
                    (length modified)
                    (mapconcat #'buffer-file-name modified ", "))
          (format "No modified buffer in %s" root))))))
;; 6b1f0c3e-8a2d-4e7b-9c5f-3d2a1e0b7f41 ends here

;; [[file:lpe-ng-claude-code-ide.org::e8f2d6b0-3c9a-4d1e-b7f5-2a6c8e0d9b43][e8f2d6b0-3c9a-4d1e-b7f5-2a6c8e0d9b43]]
(defun lpe-ng-claude-code-ide-revert-project-buffer (file discard)
  "Revert the buffer visiting FILE to the contents of FILE, and return a summary.
FILE is relative to the project root, or absolute. The unsaved changes of
the buffer are lost. Refuse unless DISCARD is true (JSON boolean). Nothing
happens when no buffer of the project visits FILE, or when its buffer is
not modified."
  (let* ((root (lpe-ng-claude-code-ide--root))
         (path (lpe-ng-claude-code-ide--expand file))
         (buffer (find-buffer-visiting path)))
    (cond ((or (null buffer) (not (lpe-ng--buffer-in-project-p root buffer)))
           (format "No buffer visits %s: nothing to revert" path))
          ((not (buffer-modified-p buffer))
           (format "No modified buffer for %s: nothing to revert" path))
          ((not (lpe-ng-claude-code-ide--json-true-p discard))
           (user-error "Refusing to discard the unsaved changes of %s: discard must be true" path))
          (t (with-current-buffer buffer (revert-buffer t t))
             (format "Reverted %s to the contents of its file" path)))))
;; e8f2d6b0-3c9a-4d1e-b7f5-2a6c8e0d9b43 ends here

;; [[file:lpe-ng-claude-code-ide.org::23e905da-52c0-4f21-89fc-a5900acf1692][23e905da-52c0-4f21-89fc-a5900acf1692]]
(defun lpe-ng-claude-code-ide--tangle-file (path)
  "Tangle the Org file PATH, and return the number of tangled blocks.
Refuse if PATH is not an Org file, or if its buffer has unsaved changes.
The buffer is killed afterwards if it was not open before."
  (unless (string-suffix-p ".org" path)
    (user-error "Not an Org file: %s" path))
  (lpe-ng-claude-code-ide--call-in-file-buffer
   path (lambda () (length (delq nil (org-babel-tangle-file path))))
   :refuse-modified t))

(defun lpe-ng-claude-code-ide-tangle-project (&optional file)
  "Tangle the Org files of the current project, or only the Org FILE.
FILE is relative to the project root, or absolute. Refuse if a buffer of
the project has unsaved changes; when FILE is given, only the buffer of
FILE is checked. Return a summary."
  (let ((root (lpe-ng-claude-code-ide--root)))
    (if file
        (let ((path (lpe-ng-claude-code-ide--expand file)))
          (format "Tangled %d block(s) from %s"
                  (lpe-ng-claude-code-ide--tangle-file path) path))
      (lpe-ng-claude-code-ide--check-no-modified-buffers root)
      (let ((buffers-before (buffer-list))
            (n-files (length (lpe-ng-files-ext-exclude-path "org")))
            (n-blocks (lpe-ng-tangle-project-files)))
        (lpe-ng-claude-code-ide--kill-new-buffers buffers-before)
        (format "Tangled %d block(s) from %d Org file(s) in %s"
                n-blocks n-files root)))))
;; 23e905da-52c0-4f21-89fc-a5900acf1692 ends here

;; [[file:lpe-ng-claude-code-ide.org::1e37623f-463d-4926-ac1f-69a9ad6350f6][1e37623f-463d-4926-ac1f-69a9ad6350f6]]
(defun lpe-ng-claude-code-ide--execute-block-here (name path)
  "Execute the source block named NAME in the current buffer, visiting PATH.
Return the result of the block. Signal a user error if there is no such
block, or if its :eval header forbids the evaluation."
  (let ((position (org-babel-find-named-block name)))
    (unless position
      (user-error "No source block named %s in %s" name path))
    (goto-char position)
    (let ((eval (cdr (assq :eval (nth 2 (org-babel-get-src-block-info t))))))
      ;; "query" would ask the user, and the tool call would wait for the answer
      (when (member eval '("no" "never" "query"))
        (user-error "Block %s in %s is not evaluated: its header says :eval %s"
                    name path eval)))
    (let ((org-confirm-babel-evaluate nil))
      (org-babel-execute-src-block))))

(defun lpe-ng-claude-code-ide-execute-named-block (file name)
  "Execute the source block named NAME in the Org FILE, and save FILE.
FILE is relative to the project root, or absolute. Refuse if FILE has
unsaved changes. Return the result of the block, which is a placeholder
for an asynchronous session block."
  (let ((path (lpe-ng-claude-code-ide--expand file)))
    (lpe-ng-claude-code-ide--call-in-file-buffer
     path
     (lambda ()
       (let ((result (lpe-ng-claude-code-ide--execute-block-here name path)))
         (when (buffer-modified-p)
           (save-buffer))
         (format "Executed block %s in %s.\nResult:\n%s" name path result)))
     :refuse-modified t)))
;; 1e37623f-463d-4926-ac1f-69a9ad6350f6 ends here

;; [[file:lpe-ng-claude-code-ide.org::7c2e94a1-5d3f-4b86-a0c7-e16f8b3d2c59][7c2e94a1-5d3f-4b86-a0c7-e16f8b3d2c59]]
(defun lpe-ng-claude-code-ide-execute-named-block-unsaved (file name)
  "Execute the source block named NAME in the Org FILE, without saving FILE.
FILE is relative to the project root, or absolute. The buffer of FILE may
have unsaved changes: they are kept, and the result is only written to
the buffer. Return the value of the block, which is a placeholder for an
asynchronous session block."
  (let ((path (lpe-ng-claude-code-ide--expand file)))
    (lpe-ng-claude-code-ide--call-in-file-buffer
     path
     (lambda ()
       (format "Executed block %s in %s, without saving.\nResult:\n%s"
               name path
               (lpe-ng-claude-code-ide--execute-block-here name path))))))
;; 7c2e94a1-5d3f-4b86-a0c7-e16f8b3d2c59 ends here

;; [[file:lpe-ng-claude-code-ide.org::a94d1f6e-2b70-4c38-9e15-c7d03a8b6f24][a94d1f6e-2b70-4c38-9e15-c7d03a8b6f24]]
(defconst lpe-ng-claude-code-ide--julia-vterm-default-lines 40
  "Number of lines returned by default from a julia-vterm buffer.")

(defun lpe-ng-claude-code-ide--last-lines (text lines)
  "Return the last LINES lines of TEXT, or all of TEXT if LINES is nil.
With LINES, the trailing blank lines of TEXT are not counted. Signal a
user error if LINES is not a positive number."
  (if (null lines)
      text
    (unless (and (numberp lines) (>= lines 1))
      (user-error "lines must be a positive number: %s" lines))
    (string-join (last (split-string (string-trim-right text) "\n")
                       (truncate lines))
                 "\n")))

(defun lpe-ng-claude-code-ide-read-buffer (file &optional lines)
  "Return the text of the buffer visiting FILE, with its unsaved changes.
FILE is relative to the project root, or absolute. With LINES, return
only the last LINES lines. The first line of the answer says whether the
buffer has unsaved changes. Nothing is read from the disk: when no buffer
of the project visits FILE, the answer says so."
  (let* ((root (lpe-ng-claude-code-ide--root))
         (path (lpe-ng-claude-code-ide--expand file t))
         (buffer (find-buffer-visiting path)))
    (if (or (null buffer) (not (lpe-ng--buffer-in-project-p root buffer)))
        (format "No buffer visits %s: read the file instead" path)
      (with-current-buffer buffer
        (format "Buffer of %s (%s):\n%s"
                path
                (if (buffer-modified-p) "unsaved changes" "no unsaved changes")
                (lpe-ng-claude-code-ide--last-lines
                 (save-restriction
                   (widen)
                   (buffer-substring-no-properties (point-min) (point-max)))
                 lines))))))

(defun lpe-ng-claude-code-ide-read-julia-vterm-buffer (file &optional lines name)
  "Return the end of the julia-vterm buffer of a session of the Org FILE.
FILE is relative to the project root, or absolute. The session is the one
of the block named NAME, or the one of FILE without NAME. LINES is the
number of lines to return, `lpe-ng-claude-code-ide--julia-vterm-default-lines'
by default. When the session has no buffer, the answer says so. Signal a
user error if there is no block named NAME."
  (let* ((path (lpe-ng-claude-code-ide--expand file))
         (buffer (lpe-ng-claude-code-ide--call-in-file-buffer
                  path
                  (lambda ()
                    (goto-char (or (and name
                                        (or (org-babel-find-named-block name)
                                            (user-error "No source block named %s in %s"
                                                        name path)))
                                   (point-min)))
                    (lpe-ng--find-julia-vterm-buffer))
                  :read-only t)))
    (if (null buffer)
        (format "No julia-vterm buffer for %s: the session is not started" path)
      (with-current-buffer buffer
        (format "Buffer %s:\n%s"
                (buffer-name buffer)
                (lpe-ng-claude-code-ide--last-lines
                 (buffer-substring-no-properties (point-min) (point-max))
                 (or lines lpe-ng-claude-code-ide--julia-vterm-default-lines)))))))
;; a94d1f6e-2b70-4c38-9e15-c7d03a8b6f24 ends here

;; [[file:lpe-ng-claude-code-ide.org::6de10bca-c583-4842-90be-c15cb4e8244f][6de10bca-c583-4842-90be-c15cb4e8244f]]
(defun lpe-ng-claude-code-ide-execute-project-blocks ()
  "Execute all the source blocks of the current project, and save the files.
Refuse if a buffer of the project has unsaved changes. Return the
number of executed, failed and skipped blocks, and the error messages."
  (let ((root (lpe-ng-claude-code-ide--root)))
    (lpe-ng-claude-code-ide--check-no-modified-buffers root)
    (let* ((buffers-before (buffer-list))
           (report (let ((org-confirm-babel-evaluate nil))
                     (lpe-ng--babel-execute-files
                      (lpe-ng-files-ext-exclude-path "org")))))
      (lpe-ng-claude-code-ide--kill-new-buffers buffers-before)
      (concat
       (format "%d block(s) executed successfully, %d block(s) with errors, %d block(s) skipped"
               (plist-get report :success)
               (plist-get report :errors)
               (plist-get report :skipped))
       (when (plist-get report :messages)
         (concat "\n" (string-join (plist-get report :messages) "\n")))))))
;; 6de10bca-c583-4842-90be-c15cb4e8244f ends here

;; [[file:lpe-ng-claude-code-ide.org::4e859c88-742f-46c3-927d-6741dae73f0a][4e859c88-742f-46c3-927d-6741dae73f0a]]
(defun lpe-ng-claude-code-ide-publish-project (&optional force)
  "Publish the current project to HTML; republish everything if FORCE is true.
Refuse if a buffer of the project has unsaved changes. Return the path
of the published index."
  (let ((root (lpe-ng-claude-code-ide--root)))
    (lpe-ng-claude-code-ide--check-no-modified-buffers root)
    (let ((buffers-before (buffer-list)))
      (lpe-ng-publish-project (lpe-ng-claude-code-ide--json-true-p force))
      (lpe-ng-claude-code-ide--kill-new-buffers buffers-before)
      (format "Published %s to %s"
              root (expand-file-name "index.html" (lpe-ng-publish-dir))))))
;; 4e859c88-742f-46c3-927d-6741dae73f0a ends here

;; [[file:lpe-ng-claude-code-ide.org::32b0f764-aa9c-44bc-bbc0-03215d3952ca][32b0f764-aa9c-44bc-bbc0-03215d3952ca]]
(defun lpe-ng-claude-code-ide--snippet-files ()
  "Return the bundled snippet files, relative to `lpe-ng--snippets-dir'."
  (sort (mapcar (lambda (path) (file-relative-name path lpe-ng--snippets-dir))
                (directory-files-recursively lpe-ng--snippets-dir ""))
        #'string<))

(defun lpe-ng-claude-code-ide--snippet-header (path field)
  "Return the value of the header FIELD (\"key\", \"name\") of the snippet PATH."
  (with-temp-buffer
    (insert-file-contents path)
    (goto-char (point-min))
    (when (re-search-forward (format "^# %s: \\(.*\\)$" (regexp-quote field)) nil t)
      (string-trim (match-string 1)))))

(defun lpe-ng-claude-code-ide-list-snippets (&optional mode)
  "List the bundled snippets, with their key and name.
If MODE is a non-empty string (\"org-mode\"), list only the snippets of
that major mode."
  (let ((files (cl-remove-if-not
                (lambda (file)
                  (or (not (stringp mode)) (string-empty-p mode)
                      (string-prefix-p (file-name-as-directory mode) file)))
                (lpe-ng-claude-code-ide--snippet-files))))
    (if (null files)
        (format "No snippet found%s" (if (stringp mode) (format " for %s" mode) ""))
      (mapconcat
       (lambda (file)
         (let ((path (expand-file-name file lpe-ng--snippets-dir)))
           (format "%s\tkey: %s\tname: %s" file
                   (lpe-ng-claude-code-ide--snippet-header path "key")
                   (lpe-ng-claude-code-ide--snippet-header path "name"))))
       files "\n"))))
;; 32b0f764-aa9c-44bc-bbc0-03215d3952ca ends here

;; [[file:lpe-ng-claude-code-ide.org::5e41c72b-bfef-4202-9203-a490495fbc39][5e41c72b-bfef-4202-9203-a490495fbc39]]
(defun lpe-ng-claude-code-ide--snippet-path (snippet)
  "Return the absolute path of SNIPPET, or signal a user error.
SNIPPET is a path relative to `lpe-ng--snippets-dir' or a unique base name."
  (let* ((files (lpe-ng-claude-code-ide--snippet-files))
         (matches (if (member snippet files)
                      (list snippet)
                    (cl-remove-if-not
                     (lambda (file) (equal (file-name-nondirectory file) snippet))
                     files))))
    (cond ((null matches)
           (user-error "No snippet %s (see lpe_ng_list_snippets)" snippet))
          ((cdr matches)
           (user-error "Ambiguous snippet %s: %s" snippet (string-join matches ", ")))
          (t (expand-file-name (car matches) lpe-ng--snippets-dir)))))

(defun lpe-ng-claude-code-ide--snippet-template (path)
  "Return the template of the snippet PATH: the text after the line \"# --\"."
  (with-temp-buffer
    (insert-file-contents path)
    (goto-char (point-min))
    (unless (re-search-forward "^# --[ \t]*\n" nil t)
      (user-error "Malformed snippet (no \"# --\" line): %s" path))
    (buffer-substring-no-properties (point) (point-max))))

(defun lpe-ng-claude-code-ide-render-snippet (snippet file)
  "Return the text the SNIPPET produces when expanded in FILE.
FILE is relative to the project root, or absolute; it may not exist
yet. FILE is neither visited nor modified."
  (let ((template (lpe-ng-claude-code-ide--snippet-template
                   (lpe-ng-claude-code-ide--snippet-path snippet)))
        (path (lpe-ng-claude-code-ide--expand file t))
        (create-lockfiles nil))
    (with-temp-buffer
      (setq default-directory (file-name-directory path))
      (setq buffer-file-name path)
      (unwind-protect
          (progn
            (yas-minor-mode 1)
            (yas-expand-snippet template (point-min) (point-min))
            (yas-exit-all-snippets)
            (buffer-substring-no-properties (point-min) (point-max)))
        (set-buffer-modified-p nil)
        (setq buffer-file-name nil)))))
;; 5e41c72b-bfef-4202-9203-a490495fbc39 ends here

;; [[file:lpe-ng-claude-code-ide.org::b5f95e39-1a0c-4c5d-b2a7-074de0cad559][b5f95e39-1a0c-4c5d-b2a7-074de0cad559]]
(defun lpe-ng-claude-code-ide--tool-specs ()
  "Return the specifications of the lpe-ng tools, for `claude-code-ide-make-tool'."
  (list
   (list :name "lpe_ng_save_project_buffers"
         :function #'lpe-ng-claude-code-ide-save-project-buffers
         :category "lpe-ng"
         :description "Save modified buffers of the current project to their files, without asking, in the user's Emacs session: only the buffer of the given file, or all the modified buffers of the project if no file is given. It saves the user's own unsaved edits, so do it only as the user asked, and prefer giving the file. Other projects' buffers are not saved. Refuses a buffer whose file changed on disk since it was visited. Returns the saved files."
         :args (list (list :name "file" :type 'string :optional t
                           :description "File whose buffer is saved, relative to the project root or absolute; all the modified buffers of the project if omitted")))
   (list :name "lpe_ng_revert_project_buffer"
         :function #'lpe-ng-claude-code-ide-revert-project-buffer
         :category "lpe-ng"
         :description "Revert the buffer visiting one file of the current project to the contents of the file. This DISCARDS its unsaved changes for good. Call it only when the user explicitly asked to discard those changes, and set discard to true only then: otherwise the tool refuses. Does nothing if no buffer visits the file or if the buffer is not modified. Returns a summary."
         :args (list (list :name "file" :type 'string
                           :description "File, relative to the project root or absolute")
                     (list :name "discard" :type 'boolean
                           :description "Must be true: confirms that the unsaved changes may be discarded")))
   (list :name "lpe_ng_tangle_project"
         :function #'lpe-ng-claude-code-ide-tangle-project
         :category "lpe-ng"
         :description "Tangle the Org files of the current project with lpe-ng, in the user's Emacs session, or only the Org file given as argument. Use it after modifying code blocks, before running the tests. Refuses if a project buffer has unsaved changes (only the buffer of the file when a file is given). Returns the number of tangled blocks, and the Org files they come from."
         :args (list (list :name "file" :type 'string :optional t
                           :description "Org file to tangle, relative to the project root or absolute; all the Org files of the project if omitted")))
   (list :name "lpe_ng_execute_named_block"
         :function #'lpe-ng-claude-code-ide-execute-named-block
         :category "lpe-ng"
         :description "Execute ONE named Org Babel source block (its #+name:) in an Org file of the current project, without confirmation, and save the file. Use it for synchronous blocks (emacs-lisp, sh, julia without session, ...). For session blocks (julia-vterm), use lpe_ng_execute_named_block_unsaved instead: this tool would only save the placeholder Executing... ID. Refuses if the file has unsaved changes, and if the :eval header of the block forbids the evaluation (no, never, query). Returns the result of the block."
         :args (list (list :name "file" :type 'string
                           :description "Org file, relative to the project root or absolute")
                     (list :name "name" :type 'string
                           :description "Name of the block (value of its #+name: line)")))
   (list :name "lpe_ng_execute_named_block_unsaved"
         :function #'lpe-ng-claude-code-ide-execute-named-block-unsaved
         :category "lpe-ng"
         :description "Execute ONE named Org Babel source block in an Org file of the current project, without confirmation and WITHOUT saving: the result is only written to the buffer, and the file on disk is unchanged. Accepts a buffer with unsaved changes, which are kept. Prefer it for session blocks (julia-vterm): they are asynchronous, the tool returns a placeholder (Executing... ID), and the result replaces it later in the buffer. Read the result with lpe_ng_read_buffer, and the progress with lpe_ng_read_julia_vterm_buffer. Returns the value of the block."
         :args (list (list :name "file" :type 'string
                           :description "Org file, relative to the project root or absolute")
                     (list :name "name" :type 'string
                           :description "Name of the block (value of its #+name: line)")))
   (list :name "lpe_ng_read_buffer"
         :function #'lpe-ng-claude-code-ide-read-buffer
         :category "lpe-ng"
         :description "Return the text of the Emacs buffer visiting a file of the current project, including its unsaved changes, and say whether it has any. Use it to see what the user sees, or the result of a block run without saving; a plain file read only sees the disk. Changes nothing. If no buffer visits the file, says so: read the file instead."
         :args (list (list :name "file" :type 'string
                           :description "File, relative to the project root or absolute")
                     (list :name "lines" :type 'number :optional t
                           :description "Return only the last lines of the buffer; the whole buffer if omitted")))
   (list :name "lpe_ng_read_julia_vterm_buffer"
         :function #'lpe-ng-claude-code-ide-read-julia-vterm-buffer
         :category "lpe-ng"
         :description "Return the end of the julia-vterm terminal buffer of the session of an Org file of the current project: the buffer lpe-ng-popup-julia-vterm shows, which visits no file. Use it to follow a running block and to see Julia errors. The session is the one of the block given by name, else the :session of the file, else main. Pass the name of the block you ran when it may have its own :session. Changes nothing. If the session has no buffer, says so."
         :args (list (list :name "file" :type 'string
                           :description "Org file whose session is read, relative to the project root or absolute")
                     (list :name "lines" :type 'number :optional t
                           :description "Number of lines to return from the end of the terminal; 40 if omitted")
                     (list :name "name" :type 'string :optional t
                           :description "Name of a block (value of its #+name: line) whose session is read; the session of the file if omitted")))
   (list :name "lpe_ng_execute_project_blocks"
         :function #'lpe-ng-claude-code-ide-execute-project-blocks
         :category "lpe-ng"
         :description "Execute ALL the Org Babel source blocks of the current project, without confirmation, and save the files. WARNING: this also runs the blocks with side effects (installation scripts, ...). Prefer lpe_ng_execute_named_block. Result blocks (#+RESULTS:) are skipped. Refuses if a project buffer has unsaved changes. Returns the number of executed, failed and skipped blocks, and the error messages."
         :args nil)
   (list :name "lpe_ng_publish_project"
         :function #'lpe-ng-claude-code-ide-publish-project
         :category "lpe-ng"
         :description "Publish the current project to HTML with lpe-ng (org-publish). The sitemap index.org of the project is regenerated. Refuses if a project buffer has unsaved changes. Returns the path of the published index.html."
         :args (list (list :name "force" :type 'boolean :optional t
                           :description "If true, republish every file, ignoring timestamps")))
   (list :name "lpe_ng_list_snippets"
         :function #'lpe-ng-claude-code-ide-list-snippets
         :category "lpe-ng"
         :description "List the YASnippet snippets bundled with lpe-ng: file (to pass to lpe_ng_render_snippet), key and name. Use them to write Org blocks and headers instead of writing them from memory."
         :args (list (list :name "mode" :type 'string :optional t
                           :description "Major mode directory, for instance org-mode or emacs-lisp; all modes if omitted")))
   (list :name "lpe_ng_render_snippet"
         :function #'lpe-ng-claude-code-ide-render-snippet
         :category "lpe-ng"
         :description "Return the text an lpe-ng snippet produces when expanded in a given file (fresh block uuid, title and tangle names computed for that file). The file is not modified: insert the returned text yourself. Fields keep their default text."
         :args (list (list :name "snippet" :type 'string
                           :description "Snippet file, for instance org-mode/<C_julia, or its base name <C_julia if unique")
                     (list :name "file" :type 'string
                           :description "Target file, relative to the project root or absolute; it may not exist yet")))))
;; b5f95e39-1a0c-4c5d-b2a7-074de0cad559 ends here

;; [[file:lpe-ng-claude-code-ide.org::0d6c9e4b-73a2-4f18-b5e0-9a1c8f2d7e63][0d6c9e4b-73a2-4f18-b5e0-9a1c8f2d7e63]]
(declare-function claude-code-ide-mcp-server-get-session-context
                  "claude-code-ide-mcp-server" (&optional session-id))

(defun lpe-ng-claude-code-ide--session-directory ()
  "Return the project directory of the current Claude Code session, or nil."
  (when (fboundp 'claude-code-ide-mcp-server-get-session-context)
    (let ((dir (plist-get (claude-code-ide-mcp-server-get-session-context)
                          :project-dir)))
      (and (stringp dir) (file-directory-p dir)
           (file-name-as-directory dir)))))

(defun lpe-ng-claude-code-ide--in-session (function)
  "Return a function calling FUNCTION in the project directory of the session.
The returned function takes the same arguments as FUNCTION."
  (lambda (&rest args)
    (let ((default-directory (or (lpe-ng-claude-code-ide--session-directory)
                                 default-directory)))
      (apply function args))))
;; 0d6c9e4b-73a2-4f18-b5e0-9a1c8f2d7e63 ends here

;; [[file:lpe-ng-claude-code-ide.org::ecbc3792-5955-4cd5-9904-1f5eb76b0c98][ecbc3792-5955-4cd5-9904-1f5eb76b0c98]]
;;;###autoload
(defun lpe-ng-claude-code-ide-setup ()
  "Declare the lpe-ng tools to the MCP tools server of claude-code-ide.
claude-code-ide is optional for lpe-ng: it is only required here. If
it is not installed, signal a user error. The MCP tools server must be
enabled (`claude-code-ide-enable-mcp-server'). Return the names of the
declared tools."
  (interactive)
  (unless (and (require 'claude-code-ide nil t)
               (fboundp 'claude-code-ide-make-tool))
    (user-error "lpe-ng-claude-code-ide-setup: the optional package claude-code-ide is not available"))
  (let* ((specs (lpe-ng-claude-code-ide--tool-specs))
         (names (mapcar (lambda (spec) (plist-get spec :name)) specs)))
    (when (boundp 'claude-code-ide-mcp-server-tools)
      (setq claude-code-ide-mcp-server-tools
            (cl-remove-if (lambda (tool) (member (plist-get tool :name) names))
                          claude-code-ide-mcp-server-tools)))
    (dolist (spec specs)
      (apply #'claude-code-ide-make-tool
             (plist-put (copy-sequence spec) :function
                        (lpe-ng-claude-code-ide--in-session (plist-get spec :function)))))
    (when (called-interactively-p 'interactive)
      (message "lpe-ng: %d Claude Code tools declared" (length names)))
    names))
;; ecbc3792-5955-4cd5-9904-1f5eb76b0c98 ends here

;; [[file:lpe-ng-claude-code-ide.org::89bf24ac-aa57-4c71-b4e5-71c41327bf4e][89bf24ac-aa57-4c71-b4e5-71c41327bf4e]]
(provide 'lpe-ng-claude-code-ide)
;; 89bf24ac-aa57-4c71-b4e5-71c41327bf4e ends here
