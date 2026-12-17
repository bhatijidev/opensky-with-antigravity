# Opensky with Antigravity (Windows)

Run **Opensky** powered by **Antigravity CLI (`agy`)** and a local OpenAI-compatible proxy (`http://127.0.0.1:8877/v1`) — with **multi-account auto-failover** and **optional local Whisper voice input (`127.0.0.1:8178`)**.

Zero hardcoded paths. Ready to clone, run, and share.

---

## ⚡ 1-Click Setup (PowerShell)

```powershell
git clone <YOUR_REPO_URL>
cd opensky-with-antigravity
powershell -ExecutionPolicy Bypass -File .\setup.ps1
```

### Setup Options
- Custom port or model:
  ```powershell
  powershell -ExecutionPolicy Bypass -File .\setup.ps1 -Port 8877 -Model gemini-4-hydrogen
  ```
- Also install local Whisper server dependencies (for Opensky's Mic button):
  ```powershell
  powershell -ExecutionPolicy Bypass -File .\setup.ps1 -InstallVoice
  ```

---

## 🤖 AI Agent 1-Click Prompt

Share this repo with any AI coding agent (Antigravity, Claude Code, Cursor) and say:
> **"Setup Opensky with Antigravity from this repository on my system."**

The agent will read [`AGENTS.md`](./AGENTS.md) and run `setup.ps1` automatically.

---

## 🔄 Multi-Account Login & Auto-Failover

Add multiple Google accounts so if one hits `429` quota or expires, the proxy automatically fails over to the next ready account:

- Double-click **`add-account.bat`** (or run `python antigravity_proxy.py --add-account`)
- List accounts: `python antigravity_proxy.py --list-accounts` or visit `http://127.0.0.1:8877/accounts`

---

## 🧠 Supported Models

- `gemini-4-hydrogen` (Medium) — default
- `gemini-4-hydrogen-high` (High)
- `gemini-3.8-flash`
- `gemini-3.5-flash`
- `gemini-2.5-pro`
- `gemini-2.5-flash`
- `claude-sonnet-4.6`
- `claude-opus-4.6`

---

## 🎙️ Local Mic / Whisper Support (`http://127.0.0.1:8178`)

If you run `setup.ps1 -InstallVoice`, a local `faster-whisper` server starts automatically on `127.0.0.1:8178` and registers on Windows Startup so Opensky's microphone button works offline.
