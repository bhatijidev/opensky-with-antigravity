# Opensky with Antigravity (Windows)

Run **Opensky** powered by **Antigravity CLI (`agy`)** and a local OpenAI-compatible proxy (`http://127.0.0.1:8877/v1`) — with **multi-account auto-failover**, **vision + tool-calling fixes**, and **ultra-fast preloaded local Whisper voice input (`127.0.0.1:8178`)**.

Zero hardcoded paths. Ready to clone, run, and share.

---

## 1-Click Setup (PowerShell)

```powershell
git clone https://github.com/bhatijidev/opensky-with-antigravity.git
cd opensky-with-antigravity
powershell -ExecutionPolicy Bypass -File .\setup.ps1
```

### Setup Options
- Custom port or model:
  ```powershell
  powershell -ExecutionPolicy Bypass -File .\setup.ps1 -Port 8877 -Model gemini-3-flash
  ```
- Also install local Whisper server dependencies (for Opensky's Mic button):
  ```powershell
  powershell -ExecutionPolicy Bypass -File .\setup.ps1 -InstallVoice
  ```

---

## AI Agent 1-Click Prompt

Share this repo with any AI coding agent (Antigravity, Claude Code, Cursor) and say:
> **"Setup Opensky with Antigravity from this repository on my system."**

The agent will read [`AGENTS.md`](./AGENTS.md) and run `setup.ps1` automatically.

---

## Multi-Account Login & Auto-Failover

Add multiple Google accounts so if one hits `429` quota or expires, the proxy automatically fails over to the next ready account:

- Double-click **`add-account.bat`** (or run `python antigravity_proxy.py --add-account`)
- List accounts: `python antigravity_proxy.py --list-accounts` or visit `http://127.0.0.1:8877/accounts`

---

## Supported Models & Vision Speed Benchmark

Measured with a real screenshot + `desktop_actions` tool call via `http://127.0.0.1:8877/v1`:

| Model | Latency | Notes |
| :--- | :--- | :--- |
| **`gemini-3-flash`** (default) | **~1.35 s** | Fastest + accurate click coordinates |
| `gemini-2.5-flash` | ~1.84 s | Fast fallback |
| `gemini-4-hydrogen` | ~20.9 s | Slow for multi-step screenshots |
| `gemini-4-hydrogen-high` | Higher | Best for text reasoning |
| `claude-sonnet-4.6` / `claude-opus-4.6` | Varies | Supported via proxy |

Other available IDs: `gemini-3.8-flash`, `gemini-3.1-pro`, `gemini-3.1-pro-high`, `gemini-2.5-pro`.

---

## Local Mic / Whisper Support (`http://127.0.0.1:8178`)

Running `setup.ps1 -InstallVoice` starts a local `faster-whisper` (`base`, `int8`, `beam_size=1`, preloaded on startup, `cpu_threads`) server on `127.0.0.1:8178` and registers it on Windows Startup so Opensky's microphone button responds in ~0.6s offline.

---

## Optional: Verified Opensky v0.8.0 Windows Fixes

`setup.ps1` leaves Opensky's installed binary completely unmodified. If you hit Windows-specific Opensky `v0.8.0` issues (`Paused · You took control`, `open chrome` `ENOENT`, bar hiding while thinking, `patchMatches` aborting `press enter`, or slow typing delays), see [`WINDOWS_PATCHES.md`](./WINDOWS_PATCHES.md) for the exact verified patch list.

---

## What's Inside
- `antigravity_proxy.py` — OpenAI-compatible proxy with multi-account failover, Windows Credential Manager token fallback, Gemini `inlineData` image support, and `tool_call_id` → function-name mapping.
- `whisper_server.py` — Fast preloaded local Whisper STT server (`POST /inference`, `GET /health`).
- `setup.ps1` — Dynamic Windows setup (`OPENSKY_CUSTOM_*`, `preferences.json`, Startup VBS, `shareControls: false`, `gemini-3-flash`).
- `add-account.bat` / `start-proxy.bat` — Quick launchers.
- `AGENTS.md` — Autonomous setup guide for AI agents.
- `WINDOWS_PATCHES.md` — Documented Opensky `v0.8.0` Windows bug fixes & latency tuning.
