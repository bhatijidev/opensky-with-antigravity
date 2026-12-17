@echo off
title Antigravity Proxy (localhost:8877)
cd /d "%~dp0"
python "%~dp0antigravity_proxy.py" --port 8877
pause
