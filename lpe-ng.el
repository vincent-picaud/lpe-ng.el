;;; lpe-ng.el --- -*- lexical-binding: t; buffer-read-only: t -*-

;; Copyright (C) 2026  Vincent Picaud

;; Author: Vincent Picaud <picaud.vincent@gmail.com>
;; Version: 0.0.0
;; Package-Requires:
;; (require 'project)
;; (require 'f)
;; (require 'ob-core)
;; Keywords: bibtex
;; URL: https://github.com/vincent-picaud/lpe-ng.el

;;; Commentary:
;; read-only, tangled from lpe.org

;;; Change Log:
;; Version 0.0.0 
;; * WIP !

;;; Code:

;; -------->>  [[file:lpe-ng.org::3af063fa-585e-49fc-94a3-983a8b59264b][3af063fa-585e-49fc-94a3-983a8b59264b]]
(require 'project)
(require 'f)
(require 'ob-core)
;; --------<<  3af063fa-585e-49fc-94a3-983a8b59264b ends here


;; -------->>  [[file:lpe-ng.org::5c66ca33-9654-460f-afe2-f1b50e08728c][5c66ca33-9654-460f-afe2-f1b50e08728c]]
(defun lpe-ng-project-root ()
  "Return the project root directory as an absolute path.
Returns nil if not in a project."
  (let ((project (project-current)))
    (when project
      (let ((root (project-root project)))
        (when (file-directory-p root)
          (expand-file-name root))))))
;; --------<<  5c66ca33-9654-460f-afe2-f1b50e08728c ends here


;; -------->>  [[file:lpe-ng.org::0fd8c5a2-1c6b-4f3a-9b7e-2e8a1f4d6c10][0fd8c5a2-1c6b-4f3a-9b7e-2e8a1f4d6c10]]
(defun lpe-ng-project-name ()
  "Return the current project name (basename of the project root).
Returns nil if not in a project."
  (let ((root (lpe-ng-project-root)))
    (when root
      (file-name-nondirectory (directory-file-name root)))))
;; --------<<  0fd8c5a2-1c6b-4f3a-9b7e-2e8a1f4d6c10 ends here


;; -------->>  [[file:lpe-ng.org::541e4d04-9cd7-484e-8d09-ae1e2310b0f6][541e4d04-9cd7-484e-8d09-ae1e2310b0f6]]
(defun lpe-ng-generated-dir ()
  "Current generated dir."
  (f-join (lpe-ng-project-root) "generated"))

(defun lpe-ng-test-dir ()
  "Return absolute path to test dir."
  (f-join (lpe-ng-project-root) "test"))

(defun lpe-ng-data-dir ()
  "Return absolute path to data dir."
  (f-join (lpe-ng-project-root) "data"))
;; --------<<  541e4d04-9cd7-484e-8d09-ae1e2310b0f6 ends here


;; -------->>  [[file:lpe-ng.org::ab243d7c-91f6-42ac-8e74-55b14104683e][ab243d7c-91f6-42ac-8e74-55b14104683e]]
(provide 'lpe-ng)
;; --------<<  ab243d7c-91f6-42ac-8e74-55b14104683e ends here

