# Build, test and lint raven-mode.
#
#   make test       run the ERT tests
#   make compile    byte-compile; any warning fails the build
#   make lint       run checkdoc and package-lint
#   make            all three
#
# Pick another Emacs with: make EMACS=/path/to/emacs test

EMACS ?= emacs
BATCH  = $(EMACS) -Q --batch -L . --eval '(setq load-prefer-newer t)'

# package-lint is installed here, not in your own Emacs setup.
ELPA = $(CURDIR)/.elpa

.PHONY: all test compile lint checkdoc package-lint clean

all: compile lint test

test:
	$(BATCH) -l test/raven-mode-test.el -f ert-run-tests-batch-and-exit

compile:
	$(BATCH) --eval '(setq byte-compile-error-on-warn t)' \
	  -f batch-byte-compile raven-mode.el

lint: checkdoc package-lint

# checkdoc prints its findings but always exits 0, so count them.
checkdoc:
	$(BATCH) -l checkdoc \
	  --eval '(defvar raven-checkdoc-count 0)' \
	  --eval "(advice-add 'checkdoc-error :before (lambda (&rest _) (setq raven-checkdoc-count (1+ raven-checkdoc-count))))" \
	  --eval '(checkdoc-file "raven-mode.el")' \
	  --eval '(kill-emacs (min raven-checkdoc-count 1))'

package-lint: $(ELPA)
	$(BATCH) -l package --eval '(setq package-user-dir "$(ELPA)")' \
	  -f package-initialize -l package-lint \
	  -f package-lint-batch-and-exit raven-mode.el

$(ELPA):
	$(BATCH) -l package --eval '(setq package-user-dir "$(ELPA)")' \
	  --eval "(add-to-list 'package-archives '(\"melpa\" . \"https://melpa.org/packages/\") t)" \
	  -f package-initialize \
	  -f package-refresh-contents \
	  --eval "(package-install 'package-lint)"

clean:
	rm -f *.elc test/*.elc
	rm -rf $(ELPA)
