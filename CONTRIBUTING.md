# Contributor Guide

This document is for developers and maintainers of im_flutter_sdk; it covers repository structure, environment preparation, verification methods, and the release process. SDK users should read [im_flutter_sdk/README.md](im_flutter_sdk/README.md).

## Repository Structure

Federated Plugin architecture; package pubspecs declare hosted version dependencies for publishing, with gitignored local overrides for development:

| Package | Responsibility |
|---|---|
| `im_flutter_sdk/` | Main package: public API, Models, Managers, includes the minimal `example/` published to pub.dev |
| `im_flutter_sdk_interface/` | Platform interface layer: MethodChannel abstraction |
| `im_flutter_sdk_android/` | Android platform implementation |
| `im_flutter_sdk_ios/` | iOS platform implementation |

Call chain: `Dart API → MethodChannel (interface) → Native Wrapper → HyphenateChat SDK`. Changing the interface affects all upper-layer packages.

Beyond the four packages, the repository root also contains: `Makefile` (local development entry point), `workbench/` (internal visual API test app, plus the single-device and multi-device test assets under `workbench/single/` and `workbench/multi/`), `ci/` (quality gate and device test scripts), `workbench/single/auto_report.dart` (auto-mode runner), `docs/porting/<version>/` (diff, contract, implementation, and acceptance docs for each version upgrade), `artifacts/` (local run artifacts, gitignored).

## Environment Preparation

Requires Flutter, Xcode + CocoaPods (iOS), and Android Studio (Android).

> **Flutter version**: use **Flutter 3.47.0** consistently for developing this repository (matching `FLUTTER_VERSION` in CI's `.github/workflows/ci.yml`). The dev dependency `flutter_lints 6` requires Dart >= 3.8 (Flutter >= 3.32); below that version the repository's dev dependencies cannot be resolved. The Flutter >= 3.3.0 declared in each package's `environment` is the minimum supported version for SDK users — do not confuse the two.

The `Makefile` at the project root is the local development entry point; run `make setup` for first-time setup. `make help` lists all targets:

| target | Purpose |
|--------|---------|
| `make setup` | Runs `config` + `deps` + `pods` in sequence |
| `make config` | Generates `~/.config/easemob-im/flutter/config.local.json` (from `workbench/templates/config.local.example.json`) and a placeholder `workbench/lib/env.dart` (from `workbench/templates/env.example.dart`); skipped if they already exist |
| `make env-gettoken` | Exchanges user tokens for each account on the host per `~/.config/easemob-im/flutter/config.local.json` and writes `workbench/lib/env.dart` directly; exits non-zero when required fields are missing or still `TODO` |
| `make local-deps` | Generates gitignored local dependency overrides for the main package, Android, iOS, and workbench; preserves existing files |
| `make deps` | Runs `make local-deps`, then `flutter pub get` in the workbench directory |
| `make pods` | Runs `deps` first, then uses mtime to check whether Podfile/podspec is newer than Podfile.lock, running `pod install` in `workbench/ios` only when needed |
| `make auto-report PLATFORM=<android\|ios> [DEVICE=<id>] [SCRIPT=<json>]` | Runs the 5.0.0 auto script and writes a traceable report to `artifacts/single/<timestamp>/<platform>/` (on Android it first ensures the debug build is installed, then pushes the script into the app's internal directory by App uid) |
| `make auto-compare ANDROID=<run-dir> IOS=<run-dir>` | Compares two Android/iOS runs of the same path; exits non-zero when steps diverge |
| `make clean` | Cleans the workbench's build artifacts, iOS Pods, and Podfile.lock |
| `make help` | Shows all commands |

> **Important**: after changing the native dependency version (e.g. HyphenateChat) in `im_flutter_sdk_ios.podspec`, you must run `make pods`. `flutter run` does not track podspec changes and will skip pod install, causing iOS to compile against the old native SDK and fail with compilation errors.

### Local Dependencies and Publishing

Run `make local-deps` (or `bash ci/use_local_packages.sh`) to create `pubspec_overrides.yaml` beside the pubspecs of the main package, Android, iOS, and workbench. The interface package has no sibling dependencies and needs no override. The repository's `.gitignore` already excludes these files at every depth; only the generator is committed. Existing override files are preserved.

Overrides apply to the package being resolved, not to packages that depend on it. The workbench therefore needs its own overrides for interface, Android, and iOS, even though its main SDK dependency already uses `path: ../im_flutter_sdk`. `make deps`, `make auto-report`, and the CI quality/build/device-test entry points generate the local files before resolving dependencies.

The published Android/iOS `5.0.0` packages depend on `im_flutter_sdk_interface: ^4.15.0+1`. Keep this hosted constraint in the three dependent packages for this release: changing only the main package to interface `5.0.0` would conflict with the published platform packages. Local overrides intentionally select the checked-out interface `5.0.0`. Package versions and dependency compatibility ranges are separate concerns.

For release validation, use a checkout without overrides, or temporarily move the four override files out of the checkout and restore them afterward. Run `dart pub publish --dry-run` inside each publishable package; do not invoke the local-development setup during this check. A successful check with overrides does not establish that the hosted dependency graph resolves. Publish new versions in dependency order: interface, Android/iOS, then the main package. An already-published version cannot be uploaded again.

## Test Data Preparation

Manual and single-device script modes use [the workbench environment](workbench/README.md#setup). Multi-device execution uses the standalone im-test-orchestrator repository, invoked through [workbench/multi/multi.sh](workbench/multi/multi.sh), with case files in `workbench/multi/cases/` and its own account preparation. `make config` creates `~/.config/easemob-im/flutter/config.local.json` without overwriting an existing file.

Workbench run data is prepared in two steps; both products are local files and neither is committed:

1. **Credentials and test data**: `make config` generates `~/.config/easemob-im/flutter/config.local.json`; fill in `restApi`, `appKey`, `clientId` / `clientSecret`, plus the test `accounts`, `groups`, and `rooms` per the `TODO` placeholders in `workbench/templates/config.local.example.json`.
   - Move any previous `workbench/config.local.json` outside Git before setup. Set `FLUTTER_CHAT_CONFIG` to an absolute external path to select a different file.
   - Private deployment is not a separate mode: set the top-level `enablePrivateConfig` to `true` and fill in `webSocketServer` / `restServer` / `msyncServer`; the generated `env.dart` will carry these server fields and force `enableDNSConfig=false`.
2. **Environment and tokens**: `make env-gettoken` exchanges an app token for each account's user token on the host and writes them directly into `workbench/lib/env.dart`. The app token, `clientId` and `clientSecret` are not written to the env file.

Install Python 3 and Gitleaks v8 (`brew install gitleaks` on macOS). Run `make hooks` after cloning or updating the rules to refresh the shared pre-commit and pre-push checks for all worktrees. To reproduce the GitHub Actions check for pull requests and all branch and tag pushes, run `python3 scripts/secret_guard.py ci <full-base-sha>`.

## Running and Verification

The workbench is a visual API test app supporting two modes:

- **Manual mode**: initialize → log in → search for an API → fill in JSON parameters and call; results and listener callbacks are viewed in the floating log.
- **Script mode** (suited for AI / automation): pass a JSON script via `--dart-define=API_SCRIPT=...` to execute a batch of APIs in order; each event is output as a single-line JSON with the `[APITEST]` prefix to stdout and a log file.

For page flows, script fields (`steps`, `expect`, `$config.*` / `$prev` / `$step.<id>.*` references, `timeoutMs`), log channels, and Android path caveats, see [workbench/README.md](workbench/README.md). Manual runs:

```bash
cd workbench
flutter run -d <device>                                       # manual mode
flutter run -d <device> --dart-define=API_SCRIPT=<script path>  # script mode
```

For 5.0.0, the logged-in scripts are split into positive/negative paths (both single-account):

- `workbench/single/cases/script_500_apis_positive.json`: the normal path — 20 steps, all expected to succeed, including batch interfaces mixed with unparseable message ids;
- `workbench/single/cases/script_500_apis_negative.json`: the error path — 10 steps, each expecting a specific error code. Among them, passing a missing message to `fetchGroupMessageReadReceipts` crashes the Android native process, so that step is not executed; the runner always records a `fetch-group-receipt-missing-disabled` candidate.

When evidence needs to be preserved, use the runner at the repository root (more reproducible than typing `flutter run` by hand: it automatically boots/activates the emulator and pushes the script into the Android app's private directory):

```bash
make auto-report PLATFORM=android DEVICE=emulator-5554
make auto-report PLATFORM=ios DEVICE=<udid of a booted simulator>
make auto-report PLATFORM=android SCRIPT=workbench/single/cases/script_500_apis_negative.json
make auto-compare ANDROID=artifacts/single/<ts>/android IOS=artifacts/single/<ts>/ios
```

Each run writes `run.json`, `events.jsonl`, `crash.log`, `steps.json`, `summary.md`, and `issues.md` under `artifacts/single/<timestamp>/<platform>/`; comparisons write `comparison-<path>-<timestamp>.md` under `artifacts/single/`. Reports may contain account and resource identifiers, so the entire `artifacts/` directory is gitignored; only reviewed and sanitized conclusions go into `docs/porting/`.

### Quality Gate

`ci/run_quality.sh` is CI's quality job — locally and in CI the same gate applies. It first generates local SDK overrides with `ci/use_local_packages.sh`, then calls `ci/ensure_workbench_env.sh`: if `workbench/lib/env.dart` does not exist, it generates an empty placeholder from `workbench/templates/env.example.dart`; if it already exists, it is kept as-is. This file is gitignored; without it a fresh checkout of the workbench cannot compile at all, and `flutter analyze` directly reports `Target of URI doesn't exist: '../env.dart'`. The script fills in only this one file — it **does not generate `~/.config/easemob-im/flutter/config.local.json`**: the credentials in that file belong to each user's own environment configuration, read only by local `make env-gettoken`; CI does not fabricate one for anyone. It then runs in order:

1. `flutter pub get` in the 5 packages in sequence;
2. `dart format --set-exit-if-changed`: checks only changed `.dart` files; the baseline is specified by `FORMAT_BASE_SHA` (CI passes the PR base / pre-push sha), falling back to `HEAD^` when unset locally;
3. `flutter analyze --fatal-infos` in the 5 packages in sequence: `info`-level issues also count as failures;
4. `flutter test --coverage` under `im_flutter_sdk`;
5. Three consistency scripts: `im_flutter_sdk/tool/ci/check_case_mapping.dart` (native ↔ Flutter naming mapping), `im_flutter_sdk/tool/ci/check_contracts.dart` (MethodChannel method-name constants and routing branches on all three ends), `im_flutter_sdk/tool/ci/check_versions.dart` (pubspec versions of the 4 packages, the iOS podspec version, and the native SDK versions declared in Android `build.gradle` and the iOS podspec).

> Note: step 4 only runs `im_flutter_sdk/test/`; `workbench/test/` is outside the gate — after changing the workbench, run `cd workbench && flutter test` separately.

### Deprecated API Scan

When wrapper code calls deprecated native APIs, javac / clang emit compile-time warnings with file and line numbers. The scan script recompiles the wrappers on both platforms, keeps the full build logs, and extracts call sites from them, producing an actionable to-do list:

```bash
make scan-deprecated                # scan both platforms
make scan-deprecated PLATFORM=ios   # scan iOS only
```

- A **clean build is required**: incremental builds do not re-emit warnings for unchanged files, so the script runs `clean` for each platform first. If the parser finds reused compilation in the log (`UP-TO-DATE` / `FROM-CACHE`), it marks the scan as failed rather than reporting "0 entries".
- Only wrapper sources are scanned (`im_flutter_sdk_android/android/src/main/java`, `im_flutter_sdk_ios/ios`); third-party warnings from the workbench and Pods / pub cache do not enter the report.
- Android requires `-Xlint:deprecation` (AGP does not enable it by default — it only prints `Note: ...` without file/line numbers), injected via `ci/enable_deprecation_lint.gradle` with `-I`, **without modifying the plugin's own build.gradle**, so user builds are unaffected.
- Artifacts are written to `artifacts/ci/<timestamp>/deprecated/` (gitignored): `{android,ios}-raw.log` raw build logs, `{android,ios}-deprecated-api.json`, and the `native-deprecated-api.md` summary report.
- Report-only, non-blocking: finding deprecated calls does not fail the command; only build failures or untrustworthy logs do. For the parsing contract and CI reuse plan, see [docs/spec/2026-09-21-deprecated-api-scan-spec.md](docs/spec/2026-09-21-deprecated-api-scan-spec.md).

### Device Integration Tests

Every device task on CI has an equivalent local script; the scripts first compare the local Flutter version against CI's pinned 3.47.0 (a mismatch only warns):

| Workflow | Trigger | Content | Local equivalent |
|----------|---------|---------|------------------|
| `.github/workflows/ci.yml` | PR, push to `main` / `4.*` / `5.*`, manual | Quality gate + Android debug build + iOS simulator build | `bash ci/run_quality.sh` |
| `.github/workflows/ci-device.yml` | Daily schedule + manual | Four independent parallel lanes: Android/iOS logged-out smoke (`integration_test/logged_out_test.dart`, built-in public demo appKey, no credentials needed) and Android/iOS logged-in regression (base, group, contact, user info suites) | `bash ci/smoke_local.sh android\|ios` and `bash ci/nightly_local.sh android\|ios` |

> `ci-device.yml` replaces the former `device-smoke.yml` and `single-account-nightly.yml`: all four lanes are independent and run in parallel, so a failing test case or lane never delays or blocks the others. The two logged-in lanes share one test account across platforms and require multi-device login enabled on the console (the React Native device regression already runs this way).

> The cron in `ci-device.yml` (`37 18 * * *`, one hour earlier than RN's device regression) only takes effect on the **default branch** (`main`) — GitHub scheduled workflows "run the latest commit of the default branch using the default branch's workflow file", so before this file lands on the default branch, scheduled triggers on the 5.x branches will not happen; only manual dispatch works.

Android requires a booted emulator (the scripts hard-connect to `emulator-5554`); on iOS, `run_ios_simulator_test.sh` boots the simulator itself, with logs written to `artifacts/*.log` (gitignored).

The two workbench build jobs in `ci.yml` and both `run_*_test.sh` scripts call `ci/ensure_workbench_env.sh` to create the missing `workbench/lib/env.dart` placeholder without overwriting an existing file. This satisfies the compilation dependency only. CI integration tests read credentials from dart-defines; `~/.config/easemob-im/flutter/config.local.json` and `make env-gettoken` prepare data for the workbench's manual/script modes and do not supply the CI test configuration automatically.

Both `run_*_test.sh` scripts uninstall the app before running to avoid leftover login state in cold-start cases such as `FL-APP-001`. Reinstalling does not remove server-side history. Contact deletion cases prepare friendship only and check the delete API's successful completion; they do not prepare or inspect conversations or messages.

#### Cases and inputs

Five stable entry files live under `workbench/integration_test/`:

| Entry | Existing cases | Explicit synchronization / scope |
|---|---:|---|
| `logged_out_test.dart` | 17 | Conversations only; initialization and logged-out boundaries |
| `logged_in_base_test.dart` | 25 | Conversations only; authentication, messages, conversations, and local database |
| `logged_in_group_test.dart` | 5 | Conversations + joined groups; group APIs |
| `logged_in_contact_test.dart` | 5 | Conversations + contacts; contacts and blacklists |
| `logged_in_user_info_test.dart` | 1 | Conversations only + `enableUserInfo=true`; user info |

Initialization options are explicit; the base configuration does not depend on SDK
defaults. Login classification describes the precondition, so a base case may test
logout/relogin. Group message sending and friendship preparation do not move a
message case out of base. Normal cases are added to existing registration functions in `modules/`, with
negative cases in `*_cases.negative.dart`. Ordinary additions must not edit the five
stable entry files, change shared configuration, or modify execution scripts. If
a new module needs entry imports or registration wiring, explain the need and
obtain confirmation before editing the entry; this wiring is not an automatic
exception.

**Special-configuration migration pending confirmation:** three existing execution
items remain outside the normal counts above: FL-CONV-011/012 require
`autoLoadConversations=false`, and FL-CONV-013 also runs with
`enableChatroomConversation=true`. Preserve their assertions until the migration
choice is confirmed. The inventory remains 55 distinct IDs / 56 execution items;
these counts do not claim a new successful execution.

`support/` contains shared test timeout, login synchronization, and REST fixture
helpers. Current configuration and case allocation are in the [CI guide](im_flutter_sdk/docs/ci/flutter-only-ci.md),
and IDs and assertions are in [native-case-mapping.json](im_flutter_sdk/docs/ci/native-case-mapping.json).
The [API selection](docs/refs/ci-basic-api-tests/2026-11-07-api-selection.md) records
the earlier scope decisions, not the current entry layout.

The shared logged-in configuration provides six dart-defines; each entry validates the fields its cases need:

| Fields | Purpose |
|---|---|
| `E2E_APP_KEY`, `E2E_REST_API` | App identity and REST endpoint |
| `E2E_USER_ID`, `E2E_USER_TOKEN` | Account logged into the test device and its fresh user token |
| `E2E_PEER_ID` | Another prepared account in the same app, used for contacts, groups, and message sending; no second running client is required |
| `E2E_APP_TOKEN` | Fresh app token used by REST fixture preparation and verification |

The Nightly workflow and `nightly_local.sh` take the same five host inputs: `E2E_APP_KEY`, `E2E_USER_ID`, `E2E_REST_API`, `E2E_CLIENT_ID`, and `E2E_CLIENT_SECRET`. Set them as environment variables locally, or as **Environment secrets** in GitHub's `flutter-single-account` environment. Both paths call `write_e2e_dart_defines.sh`, which prepares and validates all six fields before device execution.

Preparation fetches fresh App/User tokens and ensures the reusable peer account exists through REST `autoCreateUser`. The optional `E2E_USER_SUFFIX` host input derives the effective account `${E2E_USER_ID}${E2E_USER_SUFFIX}` (and the peer `${E2E_USER_ID}${E2E_USER_SUFFIX}_ci_peer`), so parallel lanes never share server-side state: the CI logged-in lanes pin `_flutter_android` / `_flutter_ios`, and `nightly_local.sh` defaults to the same per-platform suffix when it prepares the configuration itself (pass an explicit empty value to keep the base account). The peer token is discarded; the App Token is reused by the test fixtures. No additional Secrets are needed. The JSON has mode `0600` and is removed after the run; Client ID/Secret stay on the host. Shell environment variables do not reach `String.fromEnvironment` unless explicitly included in the dart-define file.

After exporting the five inputs, run `bash ci/nightly_local.sh android` or `bash ci/nightly_local.sh ios`. Standalone configuration generation uses `bash ci/write_e2e_dart_defines.sh OUTPUT_PATH`. The token helper retains its no-argument, User-Token-only stdout contract; `--json` is the structured output consumed by the configuration generator.

For direct device execution with an already prepared, complete temporary JSON, run from the worktree root:

```bash
E2E_CONFIG_PATH="$PWD/artifacts/ci-basic-api/local/e2e-config.json" \
  bash ci/run_android_emulator_test.sh \
  integration_test/logged_in_base_test.dart android-basic-r1.log
```

For group, contact, or user-info cases, choose the corresponding entry above. For iOS, use `run_ios_simulator_test.sh` and a distinct log name. Keep the token file local with mode `0600` and delete it after execution. Tests verify prepared relations and group membership, restore changed relations/blacklists, and destroy temporary groups. Preparation or cleanup failure fails the run; it must not be hidden by weakening SDK assertions.

#### Results and evidence

Device scripts print the log path under `artifacts/`; pass a different second argument for each platform and retry to preserve earlier failures. Logs and temporary runtime evidence under `artifacts/` are gitignored. The reviewed [verification record](docs/refs/ci-basic-api-tests/2026-11-07-positive-verification.md) links to the per-case CSV and [troubleshooting record](docs/refs/troubleshooting/2026-11-07-ci-contact-fixture-sync.md). The CSV records case ID, platform, round, expected/actual behavior, result, failure stage, target execution, and evidence; device scripts do not generate it automatically.

The 22 positive cases pass on both Android and iOS. Contact deletion cases check successful API completion for both parameter values; REST result checks, local contact updates, notifications, and conversation behavior are outside these two cases. Earlier local-contact failures on both platforms remain recorded and are not considered fixed by this scope change. The 19 new negative cases expose two send-state failures on both platforms; assertions remain intact pending review. See the [negative verification record](docs/refs/ci-basic-api-tests/2026-11-07-negative-verification.md) for expected behavior, exclusions, per-round results, and logs. Cloud Nightly has not been verified with the expanded suite.

## Coding Conventions

Naming conventions, bilingual comment rules, the standard chain for adding an API (Dart → constants → Android → iOS), and the pre-commit self-check list are maintained centrally in [AGENTS.md](AGENTS.md); they apply equally to human developers and are not repeated here.

## Naming and Compatibility Conventions

- Since 4.22.0, public APIs use the unified `Chat` prefix naming (aligned with the overseas agora_chat_sdk);
- Legacy `EM*` names remain compatible via `@Deprecated` typedefs in `im_flutter_sdk/lib/em_compat.dart`; new code must not use the old names. `em_compat.dart` is generated uniformly by a script — do not add entries by hand;
- A few names that cannot be typedef'd (`ChatLog`, `ChatTools`, `ChatGroupPermissionTypeExtension`, etc.) have no legacy-name compatibility — take care when referencing them.

## Generating API Documentation

Public APIs of the main package use bilingual (Chinese + English) comments (`~english` / `~chinese` / `~end` marker blocks; format in AGENTS.md "Documentation Comment Conventions"). After modifying comments or adding APIs, regenerate the API docs to check the rendering:

```bash
cd im_flutter_sdk
scripts/gen-apidoc.sh        # Chinese version → output/apidoc-cn/
scripts/gen-apidoc.sh en     # English version → output/apidoc-en/
```

- The script strips the other language block and the marker lines in a temporary copy, then runs `dart doc` without modifying the sources; `im_flutter_sdk/output/` is gitignored and generated artifacts never enter the repository;
- The side navigation is loaded dynamically via JS and must be accessed over HTTP; double-clicking `index.html` (file:// protocol) yields a blank sidebar. Local preview:

  ```bash
  cd im_flutter_sdk/output/apidoc-cn && python3 -m http.server 8765
  # open http://localhost:8765/ in a browser
  ```

- For deployment, serve the contents of `output/apidoc-cn/im_flutter_sdk/` as the site root (class pages must be mounted under the root path);
- `dart doc` reports unresolved doc reference warnings for `[xxx]`-style text in comments — a pre-existing style issue that does not affect generation.

## Version Numbers and CHANGELOG

- The four sub-packages must keep identical version numbers; modifying only one of them is forbidden.
- When to bump `major.minor.patch` versus the build number (`5.1.0+1`): see AGENTS.md "Version Number Rules".
- The CHANGELOG keeps one `## <version>` entry per version; the 5.x line is English-only. Public API names in entries must use the new naming (`Chat*`); legacy `EM*` names must not appear.
- When adding an API: the main package's CHANGELOG records the new API entry; the interface / android / ios CHANGELOGs record their respective actual changes.

## Branching and Release Process

- Branch model and iron rules: see `AGENTS.md` "Git Branch Management (Iron Rules)". This section covers only release actions.
- **Each release version corresponds to a branch with the same name** (e.g. `5.1.0`), which is the development vehicle; when publishing to pub.dev, place a same-named tag on the release commit (e.g. `5.1.0`; a wrapper-only fix release is tagged with its build number, e.g. `5.1.0+1`) to pin the exact published version. 3.x leftover tags are history only.
- The default branch is `main` (renamed from `flutter2_stable`); `4.x` / `5.x` are long-term lines and `ohos` is the independent HarmonyOS line; `alpha`, `dev` etc. are feature or historical branches — no version development on them.
- Version development flow:
  1. After confirming the working tree is clean, create a branch named after the target version **from the corresponding long-term line** (4.x versions from `4.x`, 5.x versions from `5.x`);
  2. Complete development and verification on that branch: pass the quality gate with `bash ci/run_quality.sh`, build and run the workbench on both Android/iOS, and run through `script_500_apis_positive.json` / `script_500_apis_negative.json` (or `make auto-report`), keeping the reports;
  3. After verification passes, merge forward in the order version branch → long-term line → `main` (see the AGENTS.md iron rules).
- Version upgrades (aligning with the public APIs of a new native SDK version) have a dedicated workflow and acceptance report template; see the `platform-sdk-porting-v2` skill in the team workspace and past upgrade reports.
