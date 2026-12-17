# Opensky with Antigravity (Windows)

Run **Opensky** powered by **Antigravity CLI (`agy`)** and a local OpenAI-compatible proxy (`http://127.0.0.1:8877/v1`) — with **multi-account auto-failover**, **vision + tool-calling fixes**, and **ultra-fast preloaded local Whisper voice input (`127.0.0.1:8178`)**.

Zero hardcoded paths. Built so **any AI agent** can understand, install, configure, and verify everything automatically.

---

## Copy-Paste 1-Line Prompt for Any AI Agent

Paste this single line into **Antigravity, Claude Code, Cursor, Codex, Windsurf, Gemini CLI, or GitHub Copilot** on any Windows PC:

> **Clone `https://github.com/bhatijidev/opensky-with-antigravity`, read `AGENTS.md`, and automatically install and set up everything end-to-end (including Opensky, Antigravity proxy, and local Whisper voice). Only pause if browser login is needed.**

The repo ships native instruction files for every major agent (`AGENTS.md`, `CLAUDE.md`, `GEMINI.md`, `.cursorrules`, `.github/copilot-instructions.md`) — all pointing to `AGENTS.md`.

---

## Manual 1-Click Setup (PowerShell)

```powershell
git clone https://github.com/bhatijidev/opensky-with-antigravity.git
cd opensky-with-antigravity
powershell -ExecutionPolicy Bypass -File .\setup.ps1 -InstallVoice
```

### What `setup.ps1` Handles Automatically
- Installs **Python 3.11+** via `winget` if missing
- Installs **Antigravity CLI (`agy`)** if missing
- Downloads, **SHA-256 verifies**, and silently installs the latest official unmodified **Opensky** Windows release if missing
- Starts **`antigravity_proxy.py`** detached on `http://127.0.0.1:8877/v1` and registers Windows Startup auto-launch
- Configures User env vars (`OPENSKY_CUSTOM_API_KEY`, `OPENSKY_CUSTOM_BASE_URL`) and `%APPDATA%\Opensky\preferences.json` (`gemini-3-flash`, `shareControls: false`, `pointerMode: "controller"`)
- With `-InstallVoice`: installs Whisper deps in `.venv`, launches preloaded **`whisper_server.py`** on `127.0.0.1:8178`, and registers Startup auto-launch
- Prints a machine-readable `SETUP_SUMMARY_JSON` block for AI agents

### Useful Flags
- Preflight check only (no changes): `.\setup.ps1 -CheckOnly`
- Skip downloading Opensky: `.\setup.ps1 -SkipOpenskyInstall`
- Non-interactive agent run (prints `needs_login` instead of blocking on browser): `.\setup.ps1 -InstallVoice -SkipAuthWait`
- Custom port / model: `.\setup.ps1 -Port 8877 -Model gemini-3-flash`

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

`setup.ps1` leaves Opensky's installed binary completely unmodified. If you hit Windows-specific Opensky `v0.8.0` issues (`Paused · You took control`, `open chrome` `ENOENT`, bar hiding while thinking, `patchMatches` aborting `press enter`, or slow typing delays), see [`WINDOWS_PATCHES.md`](./WINDOWS_PATCHES.md).

---

## Repository Layout
- `AGENTS.md` — Canonical autonomous runbook for AI agents
- `CLAUDE.md`, `GEMINI.md`, `.cursorrules`, `.github/copilot-instructions.md` — Universal agent entrypoints pointing to `AGENTS.md`
- `setup.ps1` — Self-healing, zero-hardcoded-path Windows installer & configurator
- `antigravity_proxy.py` — OpenAI-compatible multi-account proxy with vision `inlineData` & `tool_call_id` fixes
- `whisper_server.py` — Preloaded local Whisper STT server (`POST /inference`, `GET /health`)
- `add-account.bat` / `start-proxy.bat` — Quick launchers
- `WINDOWS_PATCHES.md` — Optional verified Opensky `v0.8.0` Windows fixes & speed tuning
