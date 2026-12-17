# Instructions for AI Agents (Antigravity, Claude Code, Cursor, Codex)

> **Autonomous Setup Protocol:**
> When the user asks to setup **Opensky with Antigravity** from this repository, run `setup.ps1` on Windows without modifying any third-party app binaries unless the user explicitly asks to apply the optional patches in `WINDOWS_PATCHES.md`.

## Steps
1. Run in PowerShell from the repository root:
   ```powershell
   powershell -ExecutionPolicy Bypass -File .\setup.ps1
   ```
   *(Pass `-InstallVoice` if the user also wants local Whisper mic transcription on `127.0.0.1:8178`.)*
2. If `agy` is not logged in yet, ask the user to complete `agy login` (or run `.\add-account.bat`) in their browser, then re-verify `http://127.0.0.1:8877/health`.
3. Verify:
   - Proxy health: `Invoke-RestMethod http://127.0.0.1:8877/health` returns `{"status":"ok","service":"antigravity-proxy"}`.
   - Opensky config (`$env:APPDATA\Opensky\preferences.json`) has `"provider": "custom"`, `"customBaseUrl": "http://127.0.0.1:8877/v1"`, `"models.custom": "gemini-3-flash"`, and `"shareControls": false`.
   - User env vars `OPENSKY_CUSTOM_API_KEY` and `OPENSKY_CUSTOM_BASE_URL` are set.
   - If `-InstallVoice` was passed, `Invoke-RestMethod http://127.0.0.1:8178/health` returns `{"status":"ok"}`.
4. Only if the user explicitly requests Windows fixes for Opensky `v0.8.0` (false pauses, `chrome` launch, bar hiding, `patchMatches`, or latency tuning), consult `WINDOWS_PATCHES.md` and always back up `app.asar` first.
