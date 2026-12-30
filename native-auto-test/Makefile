# Linux Desktop test entry point and repo-local helpers
PY ?= $(if $(wildcard .venv/bin/python),.venv/bin/python,python3)
SKILLS := ../.agents/skills
SKILL_CREATOR ?= $(HOME)/.codex/skills/.system/skill-creator
SDK_PREFIX ?= $(IM_CPP_SDK_ROOT)
CPP_BUILD := .local/cpp-build
CPP_CONTRACT := .local/cpp-contract
QA_OUT ?= .local/cpp-qa
BUILD_JOBS ?= 1
RUN := scripts/run.sh
# Preserve quoted pytest nodeids without asking the shell to evaluate their contents.
export IM_CPP_MAKE_ARGS := $(value ARGS)
unexport ARGS

.PHONY: help package cpp-build cpp-qa cpp-contract cpp-check test-local test test-allure test-html test-chat-strict test-tools \
        ws-call ws-wait create-users delete-user contact-establish contact-delete \
        contact-block contact-unblock skills-validate clean

help:
	@echo "  package            Export standalone runner + cases + media to out/native-auto-test.tar.gz"
	@echo "  cpp-build          Build the Linux x86_64 host with SDK_PREFIX=/path/to/install"
	@echo "  cpp-qa             Build test SDK and runner with CORE_SOURCE and EMCLIENT_DEPENDENCY_ROOT"
	@echo "  cpp-contract       Offline Wrapper tests only, CORE_SOURCE=/path/to/emclient-linux"
	@echo "  cpp-check          Initialize and close the SDK pair (ARGS='--config ... --lanes 2')"
	@echo "  test-local, test   Run Linux Desktop cases, e.g. ARGS='--lanes 2 -q tests/chat'"
	@echo "  test-allure        Same runner with per-run Allure reports"
	@echo "  test-html          Also write an HTML report per attempt"
	@echo "  test-tools         Run device-free controller tests"
	@echo "  ws-call            MANAGER, CMD [, INFO, DEVICE, TOPIC, EVENT, EVENT_TIMEOUT]"
	@echo "  ws-wait            [DEVICE, TOPIC] (one of CMD or EVENT)"
	@echo "  create-users       USERS='u1 u2' or FROM_FILE=users.json [PASSWORD=1]"
	@echo "  delete-user        USERNAME=u1"
	@echo "  contact-establish  INITIATOR_DEVICE=... PEER_DEVICE=... USER_A=... USER_B=... [REASON=flow]"
	@echo "  contact-delete     INITIATOR_DEVICE=... FRIEND_USER_ID=... [KEEP_CONVERSATION=1]"
	@echo "  contact-block      DEVICE=... USER_ID=..."
	@echo "  contact-unblock    DEVICE=... USER_ID=..."
	@echo "  skills-validate    Validate repository skills and documentation"

package:
	$(PY) scripts/package_runner.py out/native-auto-test.tar.gz

cpp-build:
	cmake -S ../im_cpp_test -B "$(CPP_BUILD)" -DCMAKE_CXX_COMPILER=clang++ \
	  -DCMAKE_BUILD_TYPE=Release -UEMClient_DIR -DCMAKE_PREFIX_PATH="$(SDK_PREFIX)"
	cmake --build "$(CPP_BUILD)" --parallel 2

cpp-qa:
	@test -f "$(CORE_SOURCE)/desktop/sdk/src/backend.h" -a -d "$(EMCLIENT_DEPENDENCY_ROOT)/licenses" || \
	  { echo "Set CORE_SOURCE and EMCLIENT_DEPENDENCY_ROOT to the #2491 source and complete Linux bundle" >&2; exit 2; }
	@test "$$(uname -s)-$$(uname -m)" = Linux-x86_64
	@test ! -e "$(QA_OUT)" || { echo "Choose an unused QA_OUT directory" >&2; exit 2; }
	$(PY) ../im_cpp_test/qa/stage.py --source "$(CORE_SOURCE)" --output "$(QA_OUT)/source"
	$(PY) "$(QA_OUT)/source/desktop/tools/audit_dependencies.py" --bundle "$(abspath $(EMCLIENT_DEPENDENCY_ROOT))" \
	  --check-target linux-x86_64 --configuration Release --sqlcipher --output "$(QA_OUT)/dependencies.json"
	CC=clang CXX=clang++ CXXFLAGS=-stdlib=libc++ cmake -G Ninja \
	  -S "$(QA_OUT)/source/desktop" -B "$(QA_OUT)/build" -DCMAKE_BUILD_TYPE=Release \
	  -DEMCLIENT_DEPENDENCY_ROOT="$(abspath $(EMCLIENT_DEPENDENCY_ROOT))"
	cmake --build "$(QA_OUT)/build" --parallel "$(BUILD_JOBS)"
	ctest --test-dir "$(QA_OUT)/build" --no-tests=error --output-on-failure
	cmake --install "$(QA_OUT)/build" --prefix "$(abspath $(QA_OUT))/sdk"
	BUILD_JOBS="$(BUILD_JOBS)" bash ../im_cpp_test/qa/package.sh "$(QA_OUT)" "$(EMCLIENT_DEPENDENCY_ROOT)/licenses"

cpp-contract:
	@test -f "$(CORE_SOURCE)/desktop/sdk/src/backend.h" || { echo "Set CORE_SOURCE to emclient-linux #2491"; exit 2; }
	CXXFLAGS=-stdlib=libc++ cmake -G Ninja -S tests/tools/desktop -B "$(CPP_CONTRACT)" \
	  -DCMAKE_CXX_COMPILER=clang++ -DPython3_EXECUTABLE="$$($(PY) -c 'import sys; print(sys.executable)')" \
	  -DCORE_SOURCE="$(abspath $(CORE_SOURCE))" -DHOST_SOURCE="$(abspath ../im_cpp_test)"
	cmake --build "$(CPP_CONTRACT)" --parallel 2
	ctest --test-dir "$(CPP_CONTRACT)" --output-on-failure

cpp-check:
	@PYTHON="$(PY)" bash "$(RUN)" --check

test test-local test-allure:
	@PYTHON="$(PY)" bash "$(RUN)"

test-html:
	@PYTHON="$(PY)" bash "$(RUN)" --attempt-html

test-chat-strict:
	@PYTHON="$(PY)" bash "$(RUN)" -q tests/chat -s

test-tools:
	$(PY) -m pytest -q tests/tools

# --- WebSocket calls ---
ws-call:
	@[ -n "$(MANAGER)" ] || { echo "MANAGER is required"; exit 2; }
	@[ -n "$(CMD)" ] || { echo "CMD is required"; exit 2; }
	$(PY) scripts/ws_call.py \
	  --manager "$(MANAGER)" --cmd "$(CMD)" \
	  $(if $(INFO),--info-json '$(INFO)') \
	  $(if $(DEVICE),--device "$(DEVICE)") \
	  $(if $(TOPIC),--topic "$(TOPIC)") \
	  $(if $(ID),--id "$(ID)") \
	  $(if $(SEQUENCE),--sequence $(SEQUENCE)) \
	  $(if $(TYPE),--type $(TYPE)) \
	  $(if $(OBJ_ID),--obj-id $(OBJ_ID)) \
	  $(if $(EVENT),--wait-event "$(EVENT)") \
	  $(if $(EVENT_TIMEOUT),--event-timeout $(EVENT_TIMEOUT))

ws-wait:
	@if [ -z "$(CMD)" ] && [ -z "$(EVENT)" ]; then echo "One of CMD or EVENT is required"; exit 2; fi
	$(PY) scripts/ws_wait.py \
	  $(if $(DEVICE),--device "$(DEVICE)") \
	  $(if $(TOPIC),--topic "$(TOPIC)") \
	  $(if $(CMD),--cmd "$(CMD)") \
	  $(if $(EVENT),--event "$(EVENT)") \
	  $(if $(TIMEOUT),--timeout $(TIMEOUT))

# --- REST user provisioning ---
create-users:
	@if [ -n "$(USERS)" ]; then \
	  $(PY) scripts/create_users.py --user $(USERS) $(if $(PASSWORD),--password $(PASSWORD)); \
	elif [ -n "$(FROM_FILE)" ]; then \
	  $(PY) scripts/create_users.py --from-file $(FROM_FILE); \
	else \
	  echo "USERS='u1 u2' or FROM_FILE=users.json is required"; exit 2; \
	fi

delete-user:
	@[ -n "$(USERNAME)" ] || { echo "USERNAME is required"; exit 2; }
	$(PY) scripts/delete_user.py --username $(USERNAME)

# --- Contact flows ---
contact-establish:
	@[ -n "$(INITIATOR_DEVICE)" ] || { echo "INITIATOR_DEVICE is required"; exit 2; }
	@[ -n "$(PEER_DEVICE)" ] || { echo "PEER_DEVICE is required"; exit 2; }
	@[ -n "$(USER_A)" ] || { echo "USER_A is required"; exit 2; }
	@[ -n "$(USER_B)" ] || { echo "USER_B is required"; exit 2; }
	$(PY) scripts/contact_flow.py establish-friends \
	  --initiator-device $(INITIATOR_DEVICE) --peer-device $(PEER_DEVICE) \
	  --user-a $(USER_A) --user-b $(USER_B) $(if $(REASON),--reason "$(REASON)")

contact-delete:
	@[ -n "$(INITIATOR_DEVICE)" ] || { echo "INITIATOR_DEVICE is required"; exit 2; }
	@[ -n "$(FRIEND_USER_ID)" ] || { echo "FRIEND_USER_ID is required"; exit 2; }
	$(PY) scripts/contact_flow.py delete-friend \
	  --initiator-device $(INITIATOR_DEVICE) --friend-user-id $(FRIEND_USER_ID) \
	  $(if $(KEEP_CONVERSATION),--keep-conversation)

contact-block:
	@[ -n "$(DEVICE)" ] || { echo "DEVICE is required"; exit 2; }
	@[ -n "$(USER_ID)" ] || { echo "USER_ID is required"; exit 2; }
	$(PY) scripts/contact_flow.py block --device $(DEVICE) --user-id $(USER_ID)

contact-unblock:
	@[ -n "$(DEVICE)" ] || { echo "DEVICE is required"; exit 2; }
	@[ -n "$(USER_ID)" ] || { echo "USER_ID is required"; exit 2; }
	$(PY) scripts/contact_flow.py unblock --device $(DEVICE) --user-id $(USER_ID)

# --- Validate skills ---
skills-validate:
	$(PY) -m pytest -q tests/tools/test_harness_layout.py
	@if [ -f "$(SKILL_CREATOR)/scripts/quick_validate.py" ]; then \
	  set -e; for skill in $(SKILLS)/*/SKILL.md; do \
	    $(PY) "$(SKILL_CREATOR)/scripts/quick_validate.py" "$${skill%/*}"; \
	  done; \
	fi

clean:
	rm -rf out
