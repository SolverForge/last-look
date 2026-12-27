# Last Look Makefile
# Godot 4.7 museum-heist showcase: Rust GDExtension build, engine gate,
# Linux packaging and the csemver release train.

# ============== Colors & Symbols ==============
ifeq ($(NO_COLOR),)
COLOR := $(shell [ -t 2 ] && echo 1)
endif
ifeq ($(COLOR),1)
AMBER := \033[38;2;224;185;106m
GREEN := \033[92m
CYAN  := \033[96m
RED   := \033[91m
GRAY  := \033[90m
BOLD  := \033[1m
RESET := \033[0m
endif

CHECK := ✓
CROSS := ✗
ARROW := ▸

# ============== Project Metadata ==============
VERSION       := $(shell sed -n 's/^version = "\(.*\)"/\1/p' Cargo.toml | head -1)
GODOT_VERSION := 4.7.1-stable
GODOT         := Godot_v$(GODOT_VERSION)_linux.x86_64
CACHE         := .cache/godot
GODOT_BIN     ?= $(shell command -v godot || command -v godot4 || echo "$(CACHE)/$(GODOT)")

# ============== Phony Targets ==============
.PHONY: help banner build fmt fmt-check clippy test godot-editor godot-templates \
        game package package-windows msi run install uninstall ci-local release-dry release clean

.DEFAULT_GOAL := help

# ============== Help ==============
help: banner
	@printf "  $(GREEN)%-16s$(RESET) %s\n" "build" "compile the GDExtension and install it into bin/"
	@printf "  $(GREEN)%-16s$(RESET) %s\n" "fmt" "format the Rust sources"
	@printf "  $(GREEN)%-16s$(RESET) %s\n" "fmt-check" "verify formatting"
	@printf "  $(GREEN)%-16s$(RESET) %s\n" "clippy" "lint with -D warnings"
	@printf "  $(GREEN)%-16s$(RESET) %s\n" "test" "run the solver tests"
	@printf "  $(GREEN)%-16s$(RESET) %s\n" "godot-editor" "download Godot $(GODOT_VERSION) into $(CACHE)/"
	@printf "  $(GREEN)%-16s$(RESET) %s\n" "godot-templates" "also install the export templates"
	@printf "  $(GREEN)%-16s$(RESET) %s\n" "game" "import the project and run the engine checks"
	@printf "  $(GREEN)%-16s$(RESET) %s\n" "package" "export the Linux build into dist/"
	@printf "  $(GREEN)%-16s$(RESET) %s\n" "package-windows" "cross-build the Windows x64 MSI into dist/"
	@printf "  $(GREEN)%-16s$(RESET) %s\n" "msi" "compile the Windows MSI installer into dist/"
	@printf "  $(GREEN)%-16s$(RESET) %s\n" "run" "launch the packaged game (packages it first if missing)"
	@printf "  $(GREEN)%-16s$(RESET) %s\n" "install" "install the game to $(PREFIX)/share/last-look + bin link"
	@printf "  $(GREEN)%-16s$(RESET) %s\n" "uninstall" "remove the installed game"
	@printf "  $(GREEN)%-16s$(RESET) %s\n" "ci-local" "fmt-check, clippy, test, game"
	@printf "  $(GREEN)%-16s$(RESET) %s\n" "release-dry" "preview the next release"
	@printf "  $(GREEN)%-16s$(RESET) %s\n" "release" "gate, cut the release with csemver, gate the release commit"
	@printf "  $(GREEN)%-16s$(RESET) %s\n" "clean" "remove build, editor and package output"
	@printf "\n"

banner:
	@printf "$(AMBER)$(BOLD)LAST LOOK$(RESET)  $(GRAY)v$(VERSION)$(RESET) $(GRAY)heist against a solver-planned watch$(RESET)\n\n"

# ============== Build ==============
build: banner
	@printf "$(CYAN)$(ARROW) $(BOLD)Building the GDExtension...$(RESET)\n"
	@cargo build --release --locked && \
		install -m755 "$${CARGO_TARGET_DIR:-target}/release/liblast_look.so" bin/liblast_look.so && \
		printf "$(GREEN)$(CHECK) bin/liblast_look.so v$(VERSION)$(RESET)\n" || \
		(printf "$(RED)$(CROSS) Build failed$(RESET)\n" && exit 1)

# ============== Checks ==============
fmt:
	cargo fmt

fmt-check:
	cargo fmt --check

clippy:
	cargo clippy --release --locked --all-targets -- -D warnings

test:
	cargo test --release --locked

# ============== Godot toolchain ==============
godot-editor:
	@mkdir -p $(CACHE)
	@if [ ! -x "$(CACHE)/$(GODOT)" ]; then \
		printf "$(CYAN)$(ARROW) Downloading Godot $(GODOT_VERSION)...$(RESET)\n"; \
		curl -fsSL -o $(CACHE)/godot.zip "https://github.com/godotengine/godot-builds/releases/download/$(GODOT_VERSION)/$(GODOT).zip"; \
		unzip -q -o $(CACHE)/godot.zip -d $(CACHE); \
		chmod +x $(CACHE)/$(GODOT); \
	fi

godot-templates: godot-editor
	@if [ ! -d "$$HOME/.local/share/godot/export_templates/$(subst -stable,.stable,$(GODOT_VERSION))" ]; then \
		printf "$(CYAN)$(ARROW) Downloading export templates...$(RESET)\n"; \
		curl -fsSL -o $(CACHE)/templates.tpz "https://github.com/godotengine/godot-builds/releases/download/$(GODOT_VERSION)/Godot_v$(GODOT_VERSION)_export_templates.tpz"; \
		mkdir -p $$HOME/.local/share/godot/export_templates; \
		unzip -q -o $(CACHE)/templates.tpz -d $$HOME/.local/share/godot/export_templates; \
		mv $$HOME/.local/share/godot/export_templates/templates $$HOME/.local/share/godot/export_templates/$(subst -stable,.stable,$(GODOT_VERSION)); \
	fi

# ============== Game gate ==============
game: build
	@printf "$(CYAN)$(ARROW) $(BOLD)Engine checks...$(RESET)\n"
	@"$(GODOT_BIN)" --headless --editor --quit --path .
	@for suite in shutdown book furnishing heist campaign routes music; do \
		"$(GODOT_BIN)" --headless --audio-driver Dummy --path . --script tests/$$suite.gd || exit 1; \
	done

# ============== Packaging ==============
package: build godot-templates
	@GODOT_BIN="$(GODOT_BIN)" ./tools/package

package-windows: build godot-templates
	@GODOT_BIN="$(GODOT_BIN)" bash tools/package-windows

msi:
	@bash tools/msi

# ============== Play & install ==============
PREFIX ?= $(HOME)/.local

run: banner
	@if [ ! -x dist/last-look/LastLook ]; then \
		printf "$(CYAN)$(ARROW) $(BOLD)No packaged build yet...$(RESET)\n"; \
		$(MAKE) --no-print-directory package NO_BANNER=1; \
	fi
	@printf "$(CYAN)$(ARROW) $(BOLD)Launching Last Look v$(VERSION)...$(RESET)\n"
	@./dist/last-look/LastLook

install: package
	@printf "$(CYAN)$(ARROW) $(BOLD)Installing to $(PREFIX)/share/last-look...$(RESET)\n"
	@rm -rf $(PREFIX)/share/last-look && mkdir -p $(PREFIX)/share/last-look $(PREFIX)/bin
	@cp -r dist/last-look/. $(PREFIX)/share/last-look/
	@ln -sf $(PREFIX)/share/last-look/LastLook $(PREFIX)/bin/last-look
	@printf "$(GREEN)$(CHECK) installed: $(PREFIX)/bin/last-look v$(VERSION)$(RESET)\n"

uninstall:
	@rm -rf $(PREFIX)/share/last-look $(PREFIX)/bin/last-look
	@printf "$(GREEN)$(CHECK) removed$(RESET)\n"

# ============== Release train ==============
ci-local: fmt-check clippy test game

release-dry: banner
	csemver --dry-run

release:
	@$(MAKE) --no-print-directory ci-local NO_BANNER=1
	csemver
	@printf "$(CYAN)$(ARROW) $(BOLD)Gating the release commit...$(RESET)\n"
	@$(MAKE) --no-print-directory ci-local NO_BANNER=1

clean:
	@rm -rf .godot dist $(CACHE)
	@cargo clean
