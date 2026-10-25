EMACS ?= emacs
TEST  := test/test.el

.PHONY: all tangle snippets test

all: snippets test

tangle:
	$(EMACS) -q --batch -l org \
	  --eval '(dolist (f (list "lpe-ng.org" "test/test.org")) (org-babel-tangle-file f))'

snippets:
	$(EMACS) -q --batch -l org \
	  --eval '(org-babel-tangle-file "snippets.org")'

test: tangle snippets
	$(EMACS) -q --batch -L . -L test -l $(TEST) \
	  -f ert-run-tests-batch-and-exit
