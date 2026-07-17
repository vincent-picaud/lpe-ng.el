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


;; -------->>  [[file:lpe-ng.org::ab243d7c-91f6-42ac-8e74-55b14104683e][ab243d7c-91f6-42ac-8e74-55b14104683e]]
(provide 'lpe-ng)
;; --------<<  ab243d7c-91f6-42ac-8e74-55b14104683e ends here

