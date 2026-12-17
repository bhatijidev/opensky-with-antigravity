@echo off
title Add Antigravity Google Account
cd /d "%~dp0"
python "%~dp0antigravity_proxy.py" --add-account
echo.
python "%~dp0antigravity_proxy.py" --list-accounts
pause
