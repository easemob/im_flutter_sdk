# im_flutter_sdk project setup
# Usage: make setup

EXAMPLE_DIR := im_flutter_sdk/example
IOS_DIR     := $(EXAMPLE_DIR)/ios
ENV_TOOL    := $(EXAMPLE_DIR)/tool/env_tool.dart
PODSPEC     := im_flutter_sdk_ios/ios/im_flutter_sdk_ios.podspec
PODFILE     := $(IOS_DIR)/Podfile
PODLOCK     := $(IOS_DIR)/Podfile.lock

.DEFAULT_GOAL := help

.PHONY: help setup hooks config env-gettoken auto-report auto-compare scan-deprecated local-deps deps pods clean

help: ## Show this help
	@echo "im_flutter_sdk - project setup"
	@echo ""
	@grep -E '^[a-zA-Z_-]+:.*?## ' $(MAKEFILE_LIST) | awk 'BEGIN {FS = ":.*?## "}; {printf "  %-10s %s\n", $$1, $$2}'

setup: config deps pods ## Run all setup steps
	@echo ""
	@echo "Setup complete. Next: cd $(EXAMPLE_DIR) && flutter run -d <device>"

hooks: ## Install secret checks for all worktrees
	python3 scripts/secret_guard.py install

config: ## Create local config and placeholder env.dart if missing
	dart run $(ENV_TOOL) ensure

env-gettoken: ## Fetch tokens from external config and write example/lib/env.dart
	dart run $(ENV_TOOL) gettoken

auto-report: local-deps ## Run 5.0.0 auto mode and write a local report: make auto-report PLATFORM=android [DEVICE=...] [SCRIPT=...]
	@test "$(PLATFORM)" = "android" || test "$(PLATFORM)" = "ios" || (echo "Usage: make auto-report PLATFORM=<android|ios> [DEVICE=<id>] [SCRIPT=<json>]" && exit 2)
	dart run testing/single/auto_report.dart --platform "$(PLATFORM)" $(if $(DEVICE),--device "$(DEVICE)",) $(if $(SCRIPT),--script "$(SCRIPT)",)

auto-compare: ## Compare two finished runs: make auto-compare ANDROID=<run-dir> IOS=<run-dir>
	@test -n "$(ANDROID)" -a -n "$(IOS)" || (echo "Usage: make auto-compare ANDROID=<run-dir> IOS=<run-dir>" && exit 2)
	dart run testing/single/auto_report.dart --android-report "$(ANDROID)" --ios-report "$(IOS)"

scan-deprecated: ## Scan wrapper code for deprecated native APIs: make scan-deprecated [PLATFORM=android|ios]
	@test -z "$(PLATFORM)" || test "$(PLATFORM)" = "android" || test "$(PLATFORM)" = "ios" || (echo "Usage: make scan-deprecated [PLATFORM=<android|ios>]" && exit 2)
	bash tool/ci/scan_deprecated.sh $(PLATFORM)

local-deps: ## Create gitignored pubspec_overrides.yaml files for local SDK packages
	bash tool/use_local_packages.sh

deps: local-deps ## flutter pub get with local SDK packages
	@echo "Running flutter pub get..."
	cd $(EXAMPLE_DIR) && flutter pub get
	@echo "Done: dependencies resolved"

pods: deps ## pod install (only when needed)
	@if [ ! -f "$(PODLOCK)" ] || [ ! -d "$(IOS_DIR)/Pods" ] \
	  || [ "$(PODFILE)" -nt "$(PODLOCK)" ] \
	  || [ "$(PODSPEC)" -nt "$(PODLOCK)" ]; then \
		echo "Running pod install..."; \
		cd $(IOS_DIR) && pod install; \
		echo "Done: pods installed"; \
	else \
		echo "Skip: pods are up to date"; \
	fi

clean: ## Remove build artifacts + Pods
	cd $(EXAMPLE_DIR) && flutter clean
	rm -rf $(IOS_DIR)/Pods $(IOS_DIR)/Podfile.lock
	@echo "Done: cleaned"
