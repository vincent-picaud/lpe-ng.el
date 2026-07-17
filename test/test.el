;; -------->>  [[file:test.org::13db24e6-175a-4037-89b3-22744a8c94f2][13db24e6-175a-4037-89b3-22744a8c94f2]]
(add-to-list 'load-path
             (file-name-directory
              (directory-file-name
               (file-name-directory load-file-name))))

(require 'ert)
(require 'lpe-ng)
;; --------<<  13db24e6-175a-4037-89b3-22744a8c94f2 ends here


;; -------->>  [[file:test.org::8d2a4b1a-5e6f-4c3d-9e8f-1a2b3c4d5e6f][8d2a4b1a-5e6f-4c3d-9e8f-1a2b3c4d5e6f]]
(ert-deftest test-lpe-ng-project-root ()
  "Test that lpe-ng-project-root returns a valid directory."
  (let ((root (lpe-ng-project-root)))
    (should (stringp root))
    (should (file-directory-p root))))
;; --------<<  8d2a4b1a-5e6f-4c3d-9e8f-1a2b3c4d5e6f ends here


;; -------->>  [[file:test.org::9c1e2f3a-4b5c-4d6e-8f70-2a3b4c5d6e7f][9c1e2f3a-4b5c-4d6e-8f70-2a3b4c5d6e7f]]
(ert-deftest test-lpe-ng-project-name ()
  "Test that lpe-ng-project-name returns a non-empty string."
  (let ((name (lpe-ng-project-name)))
    (should (stringp name))
    (should (not (string-empty-p name)))))
;; --------<<  9c1e2f3a-4b5c-4d6e-8f70-2a3b4c5d6e7f ends here

