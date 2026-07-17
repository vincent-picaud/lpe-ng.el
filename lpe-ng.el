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
  "Compute project-root file."
  (let ((my-project-root (project-current)))
    (when my-project-root 
      (f-full (project-root (project-current))))))
;; --------<<  5c66ca33-9654-460f-afe2-f1b50e08728c ends here

