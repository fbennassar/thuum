# Makefile for thuum — terminal game launcher
# https://github.com/gentle-ai/thuum

PREFIX     ?= $(HOME)/.local
BINDIR     ?= $(PREFIX)/bin
CONFIGDIR  ?= $(HOME)/.config/thuum
TARGET     ?= $(BINDIR)/thuum

.PHONY: install uninstall shellcheck

install:
	@mkdir -p "$(BINDIR)" "$(CONFIGDIR)"
	@cp thuum.sh "$(TARGET)"
	@chmod +x "$(TARGET)"
	@echo "thuum installed to $(TARGET)"
	@echo "Config directory: $(CONFIGDIR)"

uninstall:
	@rm -f "$(TARGET)"
	@echo "thuum removed from $(TARGET)"
	@echo "Config at $(CONFIGDIR) was not removed (preserve your game data)."

shellcheck:
	shellcheck thuum.sh || true
