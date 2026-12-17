# Autonomous Setup Playbook for AI Agents

> **Goal:** When a user points ANY AI coding agent (Antigravity, Claude Code, Cursor, Codex, Windsurf, Gemini CLI, GitHub Copilot) at this repository and asks to install or set up Opensky with Antigravity, **execute the steps below automatically** — only pause to ask the user when interactive browser OAuth login is required or before touching any third-party app binary.

## Rules (Mandatory)
1. **Install unmodified by default:** Do NOT patch or modify `Opensky.exe` / `app.asar` unless the user explicitly asks to apply optional fixes from `WINDOWS_PATCHES.md`.
2. **Never commit secrets or user paths:** Never print, log, or commit `accounts.json`, `antigravity-oauth-token`, or hardcoded `C:\Users\<name>` paths.
3. **PowerShell 5.1 safe:** When killing Python processes, always filter `$_.Name -like "python*"` so you never terminate your own shell.

## Autonomous Execution Flow (Windows)

### Step 1 — Preflight Check (optional read-only)
```powershell
powershell -ExecutionPolicy Bypass -File .\setup.ps1 -CheckOnly
```
Parse the JSON block after `=== SETUP_SUMMARY_JSON ===`.

### Step 2 — Full Install & Setup (One Command)
Run with `-InstallVoice` so Opensky's offline microphone button works out of the box (omit `-InstallVoice` only if the user explicitly declines voice):
```powershell
powershell -ExecutionPolicy Bypass -File .\setup.ps1 -InstallVoice -SkipAuthWait
```
What `setup.ps1` does automatically:
1. Checks / auto-installs **Python 3.11+** via `winget` if missing.
2. Checks / auto-installs **Antigravity CLI (`agy`)** via `https://antigravity.google/cli/install.ps1` if missing.
3. Checks / auto-installs the **latest official unmodified Opensky Windows release** from `saadkamal/opensky` (with SHA-256 verification against `SHA256SUMS`) if missing.
4. Starts **`antigravity_proxy.py`** detached on `http://127.0.0.1:8877/v1` and registers Windows Startup auto-launch (`antigravity-proxy.vbs`).
5. Sets permanent User env vars `OPENSKY_CUSTOM_API_KEY=antigravity` and `OPENSKY_CUSTOM_BASE_URL=http://127.0.0.1:8877/v1`.
6. Configures `$env:APPDATA\Opensky\preferences.json` with:
   - `"provider": "custom"`
   - `"customBaseUrl": "http://127.0.0.1:8877/v1"`
   - `"models.custom": "gemini-3-flash"` (~15x faster than `gemini-4-hydrogen` on vision + tool calls)
   - `"shareControls": false`
   - `"pointerMode": "controller"`
7. If `-InstallVoice` is passed: creates `.venv`, installs `faster-whisper fastapi uvicorn python-multipart`, starts preloaded **`whisper_server.py`** on `http://127.0.0.1:8178`, and registers `opensky-whisper.vbs` on Startup.
8. Launches `Opensky.exe` cleanly (no console window) and prints `=== SETUP_SUMMARY_JSON ===`.

### Step 3 — Handle Authentication (`"auth": "needs_login"`)
- If `SETUP_SUMMARY_JSON.auth` is `"needs_login"`, STOP and tell the user clearly:
  - Double-click `.\add-account.bat` (or run `python .\antigravity_proxy.py --add-account`) and complete Google sign-in in the browser.
- Once the user says they signed in, re-verify:
  ```powershell
  Invoke-RestMethod http://127.0.0.1:8877/health
  Invoke-RestMethod http://127.0.0.1:8877/accounts
  ```

### Step 4 — Final Verification
Confirm and report concisely to the user:
- Proxy: `http://127.0.0.1:8877/health` → `{"status":"ok","service":"antigravity-proxy"}`
- Whisper (if enabled): `http://127.0.0.1:8178/health` → `{"status":"ok"}`
- Opensky: `Opensky.exe` running and configured to `gemini-3-flash` at `http://127.0.0.1:8877/v1`
- Multi-account tip: Run `.\add-account.bat` anytime to add extra Google accounts for automatic failover on `429`/expired tokens.

### Step 5 — Optional Opensky v0.8.0 Windows Patches (Ask First!)
Do **NOT** modify `app.asar` automatically. Only if the user reports Windows-specific issues (`Paused · You took control`, `open chrome` `ENOENT`, bar hiding while thinking, `patchMatches` aborting `press enter`) or explicitly asks for speed/Windows patches, ask permission first and follow `WINDOWS_PATCHES.md`.
