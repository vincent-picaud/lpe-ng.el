EMACS=emacs

test:
	$(EMACS) -Q --batch -L . -L test -l test/test.el \
	-f ert-run-tests-batch-and-exit

