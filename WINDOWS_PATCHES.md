# Verified Opensky v0.8.0 Windows Fixes & Speed Tuning

> **Note:** These patches are **optional** and NOT applied by `setup.ps1`. Only apply them if the user explicitly permits patching Opensky's installed `resources\app.asar`. Always back up `app.asar` to `app.asar.v080.bak` first, and unpack/repack with:
> ```powershell
> npx -y @electron/asar extract "$env:LOCALAPPDATA\Programs\opensky\resources\app.asar" "$env:TEMP\opensky-unpacked"
> # ... apply changes ...
> npx -y @electron/asar pack "$env:TEMP\opensky-unpacked" "$env:TEMP\app.asar.new" --unpack-dir "node_modules/@koromix/koffi-win32-x64"
> ```
> *(Do NOT wrap `--unpack-dir` in `{}` braces.)*

---

## 1. Upstream PRs (#250 & #260)
- **PR #250 (`handoffGuard`):** Handles transient `null` foreground window handles from `GetForegroundWindow()` during Enter key release (`app/input-guard.js`, `app/main.js`).
- **PR #260 (`Enter` repeat guard):** Prevents held Enter repeat from submitting an empty bar and toggling voice (`app/bar.js`).

## 2. False `Paused · You took control` Fixes
- **`app/input-guard.js` (`waitForEnterRelease`):** Allow keys already held at submission (e.g., `Shift` or fast key rollover while typing). Each key still loses its exception immediately on lift, and new keys, mouse buttons, or the 600ms deadline still pause.
- **`app/input-guard.js` (`handoffGuard`):** Increase `TRANSIENT_SAMPLES` from `2` (~24ms) to `8` (~96ms) so Windows focus handoff doesn't falsely abort.
- **`app/main.js` (`arm()`):** Ignore idle pointer movement while waiting for the model (`Thinking…`). Keep strict `movedDuringAction` intact inside `execute()` during actual desktop actions.
- **`app/main.js` (`release()`):** Wait `10ms` after `bar.blur(); if (previous) driver.focus?.(previous);` before checking `bar.isFocused()`, then fall back to `bar.hide(); bar.showInactive(); bar.setAlwaysOnTop(true, "floating");`.

## 3. Bar Disappearing While Working / Covered by Screenshots
- **`app/main.js` (window creation):** On `win32`, call `overlay.setContentProtection(true)` and `bar.setContentProtection(true)` (`WDA_EXCLUDEFROMCAPTURE` — keeps screenshots clean for the LLM; note it also hides the bar from Snipping Tool).
- **`app/main.js` (`prepare()`):** Skip `visibility.park()` on `win32` because `setContentProtection(true)` already excludes the bar from captures — the bar stays visible on the monitor showing `Looking…` / `Thinking…` / `Stop`.
- **`app/visibility.js` (`restore()`):** Re-assert `this.win.setAlwaysOnTop?.(true, "floating")` after `showInactive()`.

## 4. `open chrome` (`ENOENT`) & `Paused · The target changed`
- **`app/windows-apps.js`:** Add `chrome`:
  ```js
  chrome: {
    label: "Google Chrome",
    paths: ["Google/Chrome/Application/chrome.exe"],
    user: "Google/Chrome/Application/chrome.exe",
  },
  ```
- **`app/controls/review.js` (`patchMatches`):** Keep the tight `Math.min(320, Math.ceil(total * 0.003))` limit for `click` crops (so `guard.after` still detects focus rings/carets), and use `Math.ceil(total * 0.05)` (5%) for full-screen non-click actions (`press`, `type`) so Chrome autocomplete dropdowns and blinking cursors don't abort `press enter`.

## 5. Ultra-Fast Latency Tuning
- **Model:** Set `models.custom` to `gemini-3-flash` and `shareControls` to `false` in `%APPDATA%\Opensky\preferences.json` (~15x faster than `gemini-4-hydrogen` on vision+tool calls, avoids blocking on UI Automation tree walk).
- **`app/input-guard.js` (`typeWindowsText`):** Reduce per-character delay `15ms` → `2ms`.
- **`app/main.js`:** Reduce `open` `220ms` → `60ms`, `wait` `400ms` → `180ms`, move-before-click `15ms` → `4ms`, park settle `35ms` → `12ms`, post-step `55ms` → `15ms`, pre-shortcut/workflow `35ms` → `10ms`, `before.pressed` `55ms` → `20ms`.
- **`app/controls/guard.js` (`after`):** Reduce retry wait `120ms` → `40ms`.
- **`app/bar.js` (`media`):** Scale screenshot `1440` → `1280` and JPEG quality `0.78` → `0.68`.
- **`app/speech.js`:** `useLocalTranscription` `pauseBlocks` `13` → `10`, speech onset `loud >= 4` → `3`.
