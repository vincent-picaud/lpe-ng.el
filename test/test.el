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


;; -------->>  [[file:test.org::b1c2d3e4-5a6b-4c7d-8e9f-0a1b2c3d4e5f][b1c2d3e4-5a6b-4c7d-8e9f-0a1b2c3d4e5f]]
(ert-deftest test-lpe-ng-dir-functions ()
  "Test lpe-ng-generated-dir, lpe-ng-test-dir and lpe-ng-data-dir."
  (let ((root (lpe-ng-project-root)))
    (dolist (spec '((lpe-ng-generated-dir . "generated")
                    (lpe-ng-test-dir . "test")
                    (lpe-ng-data-dir . "data")))
      (let* ((fn (car spec))
             (expected-subdir (cdr spec))
             (dir (funcall fn)))
        (should (stringp dir))
        (should (string-prefix-p (file-name-as-directory root) dir))
        (should (string-suffix-p
                 (file-name-as-directory expected-subdir)
                 (file-name-as-directory dir)))))))
;; --------<<  b1c2d3e4-5a6b-4c7d-8e9f-0a1b2c3d4e5f ends here

