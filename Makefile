EMACS ?= emacs
# test/test.el first: test/test-claude-code-ide.el reuses its fixtures
TEST  := -l test/test.el -l test/test-claude-code-ide.el

.PHONY: all tangle snippets check-names test

all: snippets test

tangle:
	$(EMACS) -q --batch -l org \
	  --eval '(dolist (f (list "lpe-ng.org" "lpe-ng-claude-code-ide.org" "test/test.org" "test/test-claude-code-ide.org")) (org-babel-tangle-file f))'

snippets:
	$(EMACS) -q --batch -l org \
	  --eval '(org-babel-tangle-file "snippets.org")'

# fails if two Babel blocks of the repository share a #+name:
check-names: tangle
	$(EMACS) -q --batch -L . -l lpe-ng \
	  --eval '(when (lpe-ng-org-check-duplicate-block-names) (kill-emacs 1))'

test: tangle snippets check-names
	$(EMACS) -q --batch -L . -L test $(TEST) \
	  -f ert-run-tests-batch-and-exit
