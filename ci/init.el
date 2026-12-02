;;; init.el --- Dependencies of lpe-ng for batch runs  -*- lexical-binding: t -*-

;; Tangled from lpe-ng.org.  Loaded by the Makefile targets with
;; INIT="-l ci/init.el", for instance in GitHub Actions.

;;; Code:

(require 'package)
(require 'seq)

(setq package-user-dir (locate-user-emacs-file "elpa-ci"))

(add-to-list 'package-archives '("melpa" . "https://melpa.org/packages/") t)

(package-initialize)

;; f and yasnippet are required by lpe-ng; citeproc exports the
;; citations of the published pages (#+cite_export: csl).
(let ((missing (seq-remove #'package-installed-p '(f yasnippet citeproc))))
  (when missing
    (package-refresh-contents)
    (mapc #'package-install missing)))

;;; init.el ends here
