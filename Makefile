EMACS := emacs
TEST  := test/test.el

.PHONY: test snippets all

all: snippets test

test:
	$(EMACS) -q --batch \
	  -l org \
	  --eval '(org-babel-tangle-file "lpe-ng.org")' && \
        $(EMACS) -q --batch \
	  -l org \
	  --eval '(org-babel-tangle-file "test/test.org")' && \
	$(EMACS) -q --batch \
	  -L . \
	  -L test \
	  -l $(TEST) \
	  -f ert-run-tests-batch-and-exit

snippets:
	$(EMACS) -q --batch \
	  -l org \
	  --eval '(org-babel-tangle-file "snippets.org")'
