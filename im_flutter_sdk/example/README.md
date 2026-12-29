# IM API Tester (example)

A visual test harness for `im_flutter_sdk`. It lets a human tester — or an AI
agent — call SDK APIs with JSON parameters and inspect the results, for
verifying real data correctness after SDK upgrades.

## Setup

Before first run, from the project root:

```bash
make setup
```

Fill `~/.config/easemob-im/flutter/config.local.json` or set `FLUTTER_CHAT_CONFIG`
to another absolute file path outside Git. Run `make env-gettoken` on the host
to generate `lib/env.dart` with user tokens and test data.

## Page flow

```
Init page ──init ok──▶ Login page ──login ok──▶ Search page ──tap──▶ API call page
```

- **Init** (one-shot): edit the `EMOptions` JSON template and initialize. Cannot
  be redone without restarting the app.
- **Login**: password or token (toggle). Also hosts logout / re-login; later
  pages can navigate back here.
- **Search**: live, case-insensitive substring matching over API name and group.
- **API call**: pre-filled required-field JSON template → invoke → result JSON
  (copyable). Results are also written to the log.

The full API list is registered in `lib/registry/apis/` — add an `ApiEntry`
there to cover more APIs.

## Logs

Every event (API results, listener callbacks, lifecycle) is emitted as a
single-line JSON record:

```
[APITEST] {"ts":..., "seq":..., "source":"api.EMChatManager.sendMessage", "payload":{...}}
```

- **stdout**: prefixed with `[APITEST]`, easy to grep from `flutter run`.
- **file**: appended to `api_test.log` in the app documents directory; the
  absolute path is printed at startup (`source: "log.path"`). Prefer this
  channel on Android, where logcat may truncate long lines.
- **in-app**: a floating log ball appears after init (drag, open, clear, copy).

## Script mode (AI-friendly)

Run a whole scenario without touching the UI:

```
flutter run --dart-define=API_SCRIPT=/absolute/path/script.json \
            --dart-define=API_CONFIG=/absolute/path/config.json   # optional
```

The default test data comes from `lib/env.dart`. Use `API_CONFIG` only for
device data (app key, accounts with user tokens, group and room IDs).
Keep the external credential file on the host. Explicit `init` and `login`
blocks in the script override the derived values.

```json
{
  "steps": [
    { "api": "EMChatManager.sendMessage", "params": { "to": "$config.userId01", "chatType": 0, "direction": 0, "status": 0, "body": {"type": 0, "content": "hi"} } },
    { "api": "EMChatManager.downloadBigImage", "params": { "message": "$prev" }, "delayAfterMs": 1000 }
  ]
}
```

- `login` accepts `password` or `token`. A failed login is retried up to 5
  times (1s apart, each attempt logged) — native init can report success
  before the SDK is actually ready.
- Reference syntax (a param string that matches exactly is replaced, keeping
  the original value type):
  - `"$config.key"` / `"$config.key.sub"` — value from the config file;
  - `"$prev"` / `"$prev.a.b"` — previous step's `data` (dot path digs deeper,
    list indexes allowed);
  - `"$step.id"` / `"$step.id.a.b"` — `data` of any step that declared an
    `"id"`, for references spanning multiple steps.
- `TestUtil.writeBase64File` (script mode only, not in the registry) writes a
  base64 blob into the documents directory — use it to create local files for
  image/voice messages: `{ "api": "TestUtil.writeBase64File", "id": "f",
  "params": {"fileName": "a.png", "base64": "..."} }`, then
  `"$step.f.path"`.
- Each step is guarded by a timeout (default 30s, override per step with
  `"timeoutMs"`): a timed-out step logs `{"code": -2}` and the run continues —
  native calls sometimes never call back (e.g. some APIs while logged out).
- Steps run sequentially; a failed step is counted and does not abort the run.
- Ends with `{"source":"script.done","payload":{"total":N,"failed":M}}`; the app
  keeps running so listeners keep logging.
- Without `API_SCRIPT`, the app behaves as the manual tester above.

On Android, run `make auto-report PLATFORM=android SCRIPT=<scenario.json>`
from the repository root to transfer the scenario to the device.

## Coverage scope

Phase 1 covers the 4.22 additions plus prerequisites (init / login / logout /
sendMessage) — see `lib/registry/apis/`. Model-level additions (senderInfo, big
image fields, voice text, contact/group fields) are verified through API outputs
and event callbacks.
