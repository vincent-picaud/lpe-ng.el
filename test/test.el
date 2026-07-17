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

