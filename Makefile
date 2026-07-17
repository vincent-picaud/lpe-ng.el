EMACS := emacs
TEST  := test/test.el

.PHONY: test

test:
	$(EMACS) -q --batch \
	  -L . \
	  -L test \
	  -l $(TEST) \
	  -f ert-run-tests-batch-and-exit
