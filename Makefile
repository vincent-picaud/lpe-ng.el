EMACS := emacs
TEST  := test/test.el

.PHONY: test snippets

test:
	$(EMACS) -q --batch \
	  -L . \
	  -L test \
	  -l $(TEST) \
	  -f ert-run-tests-batch-and-exit

snippets:
	$(EMACS) -q --batch \
	  -l org \
	  --eval '(org-babel-tangle-file "snippets.org")'
