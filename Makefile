EMACS ?= emacs
# extra options after -q, e.g. INIT="-l ci/init.el" to install the dependencies
INIT  ?=
# home page of the published site (lpe-ng-publish-home-url); local index.html if empty
HOME_URL ?=
# test/test.el first: test/test-claude-code-ide.el reuses its fixtures
TEST  := -l test/test.el -l test/test-claude-code-ide.el

.PHONY: all tangle snippets check-names test publish

all: snippets test

tangle:
	$(EMACS) -q --batch $(INIT) -l org \
	  --eval '(dolist (f (list "lpe-ng.org" "lpe-ng-claude-code-ide.org" "test/test.org" "test/test-claude-code-ide.org")) (org-babel-tangle-file f))'

snippets:
	$(EMACS) -q --batch $(INIT) -l org \
	  --eval '(org-babel-tangle-file "snippets.org")'

# fails if two Babel blocks of the repository share a #+name:
check-names: tangle
	$(EMACS) -q --batch $(INIT) -L . -l lpe-ng \
	  --eval '(when (lpe-ng-org-check-duplicate-block-names) (kill-emacs 1))'

test: tangle snippets check-names
	$(EMACS) -q --batch $(INIT) -L . -L test $(TEST) \
	  -f ert-run-tests-batch-and-exit

# publishes the Org files as HTML in doc/; the ID database and the
# publish timestamps go to tmp/, leaving the user's own files untouched;
# the bibliography is ignored when its file is missing (on GitHub)
publish:
	mkdir -p tmp
	$(EMACS) -q --batch $(INIT) -L . -l lpe-ng \
	  --eval '(setq org-id-locations-file (expand-file-name "tmp/org-id-locations") org-publish-timestamp-directory (expand-file-name "tmp/org-timestamps/") lpe-ng-publish-home-url (and (not (string-empty-p "$(HOME_URL)")) "$(HOME_URL)"))' \
	  --eval '(unless (and lpe-ng-bibliography-file (file-exists-p lpe-ng-bibliography-file)) (setq lpe-ng-bibliography-file nil))' \
	  --eval '(lpe-ng-publish-project t)'
