#!/usr/bin/env make

# Test tools, pinned and verified. Installed in .tools/
# bats-core v1.14.0 (fetching by commit ID makes git verify the content)
BATS_COMMIT        := eb7f42f8d608ac693d7a4b67474f6714ea68cfc5
SHELLCHECK_VERSION := v0.12.0
SHELLCHECK_SHA256  := 28827970d4166f58329182a0593f506ea54b40e34f18414ff43392baff9dc754

TOOLS    := .tools
BATS_DIR := $(TOOLS)/bats-$(BATS_COMMIT)
BATS     := $(BATS_DIR)/bin/bats

# The pinned ShellCheck is a Linux x86_64 binary. Elsewhere, use the installed one.
ifeq ($(shell uname -sm),Linux x86_64)
SHELLCHECK     := $(TOOLS)/shellcheck-$(SHELLCHECK_VERSION)/shellcheck
SHELLCHECK_DEP := $(SHELLCHECK)
SHELLCHECK_TAR := $(TOOLS)/shellcheck-$(SHELLCHECK_VERSION).tar.xz
else
SHELLCHECK     := shellcheck
endif

.PHONY: all test lint

all: lint test

test: $(BATS)
	$(BATS) --print-output-on-failure tests/

lint: $(SHELLCHECK_DEP)
	$(SHELLCHECK) discord.sh tests/pre.bash

$(BATS):
	git init -q $(BATS_DIR)
	git -C $(BATS_DIR) fetch -q --depth 1 https://github.com/bats-core/bats-core.git $(BATS_COMMIT)
	git -C $(BATS_DIR) -c advice.detachedHead=false checkout -q $(BATS_COMMIT)

$(TOOLS)/shellcheck-$(SHELLCHECK_VERSION)/shellcheck:
	mkdir -p $(TOOLS)
	curl -fsSL -o $(SHELLCHECK_TAR) https://github.com/koalaman/shellcheck/releases/download/$(SHELLCHECK_VERSION)/shellcheck-$(SHELLCHECK_VERSION).linux.x86_64.tar.xz
	echo "$(SHELLCHECK_SHA256)  $(SHELLCHECK_TAR)" | sha256sum -c -
	tar -xJ -C $(TOOLS) -f $(SHELLCHECK_TAR)
	touch $@
