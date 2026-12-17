param(
    [int]$Port = 8877,
    [string]$Model = "gemini-3-flash",
    [switch]$InstallVoice
)

$ErrorActionPreference = "Stop"
$RepoDir = $PSScriptRoot
if (-not $RepoDir) { $RepoDir = (Get-Location).Path }

Write-Host "============================================================" -ForegroundColor Cyan
Write-Host "   Opensky + Antigravity Proxy Dynamic Setup (Windows)      " -ForegroundColor Cyan
Write-Host "============================================================" -ForegroundColor Cyan

# 1. Locate Python
$PythonCmd = Get-Command python -ErrorAction SilentlyContinue
if (-not $PythonCmd) {
    throw "Python 3.11+ not found in PATH. Install Python first: winget install Python.Python.3.11"
}
$PythonExe = $PythonCmd.Source
$PythonW = Join-Path (Split-Path $PythonExe) "pythonw.exe"
if (-not (Test-Path $PythonW)) { $PythonW = $PythonExe }
Write-Host "[ok] Python: $PythonExe" -ForegroundColor Green

# 2. Check / Install Antigravity CLI (agy)
$AgyCmd = Get-Command agy -ErrorAction SilentlyContinue
$AgyBin = Join-Path $env:LOCALAPPDATA "agy\bin"
if (-not $AgyCmd -and (Test-Path (Join-Path $AgyBin "agy.exe"))) {
    $userPath = [Environment]::GetEnvironmentVariable("PATH", "User")
    if ($userPath -notlike "*$AgyBin*") {
        [Environment]::SetEnvironmentVariable("PATH", "$userPath;$AgyBin", "User")
    }
    $env:PATH = "$env:PATH;$AgyBin"
    $AgyCmd = Get-Command agy -ErrorAction SilentlyContinue
}
if (-not $AgyCmd) {
    Write-Host "[+] Installing Antigravity CLI (agy)..." -ForegroundColor Yellow
    irm https://antigravity.google/cli/install.ps1 | iex
    $userPath = [Environment]::GetEnvironmentVariable("PATH", "User")
    if ($userPath -notlike "*$AgyBin*") {
        [Environment]::SetEnvironmentVariable("PATH", "$userPath;$AgyBin", "User")
    }
    $env:PATH = "$env:PATH;$AgyBin"
}

# 3. Ensure at least one OAuth token exists (disk, accounts.json, or Windows Cred Manager)
$TokenDir = Join-Path $env:USERPROFILE ".gemini\antigravity-cli"
$TokenFile = Join-Path $TokenDir "antigravity-oauth-token"
$AccountsFile = Join-Path $TokenDir "accounts.json"
$ProxyScript = Join-Path $RepoDir "antigravity_proxy.py"

$hasAuth = (Test-Path $TokenFile) -or (Test-Path $AccountsFile)
if (-not $hasAuth) {
    # Check Windows Credential Manager via proxy's built-in helper
    $checkCred = & $PythonExe -c "import sys; sys.path.insert(0, r'$RepoDir'); import antigravity_proxy as p; print('OK' if p._read_token_from_disk() else 'NONE')" 2>$null
    if ($checkCred -ne "OK") {
        Write-Host "[!] No Antigravity account found. Launching browser login..." -ForegroundColor Yellow
        & $PythonExe $ProxyScript --add-account
    }
}

# 4. Stop any old proxy from this port & start detached via WMI + add Windows Startup VBS
$BaseUrl = "http://127.0.0.1:$Port/v1"
$HealthUrl = "http://127.0.0.1:$Port/health"

Get-CimInstance Win32_Process | Where-Object { $_.Name -like "python*" -and $_.CommandLine -like "*antigravity_proxy.py*" } | ForEach-Object {
    Stop-Process -Id $_.ProcessId -Force -ErrorAction SilentlyContinue
}
Start-Sleep -Milliseconds 400

$StartupDir = Join-Path $env:APPDATA "Microsoft\Windows\Start Menu\Programs\Startup"
$ProxyVbs = Join-Path $StartupDir "antigravity-proxy.vbs"
$vbsContent = @"
Set WshShell = CreateObject("WScript.Shell")
WshShell.Run """$PythonW"" ""$ProxyScript"" --port $Port", 0, False
"@
$vbsContent | Out-File -Encoding ASCII $ProxyVbs

$res = Invoke-CimMethod -ClassName Win32_Process -MethodName Create -Arguments @{
    CommandLine = "`"$PythonW`" `"$ProxyScript`" --port $Port"
    CurrentDirectory = $RepoDir
}
Write-Host "[+] Starting Antigravity Proxy (PID: $($res.ProcessId))..." -ForegroundColor Yellow

$proxyReady = $false
for ($i = 0; $i -lt 15; $i++) {
    Start-Sleep -Seconds 1
    try {
        $h = Invoke-RestMethod $HealthUrl -TimeoutSec 2
        if ($h.status -eq "ok") { $proxyReady = $true; break }
    } catch {}
}
if (-not $proxyReady) {
    throw "Antigravity Proxy did not respond at $HealthUrl"
}
Write-Host "[ok] Proxy UP at $BaseUrl" -ForegroundColor Green

# 5. Configure Opensky Environment Variables & preferences.json dynamically
[Environment]::SetEnvironmentVariable("OPENSKY_CUSTOM_API_KEY", "antigravity", "User")
[Environment]::SetEnvironmentVariable("OPENSKY_CUSTOM_BASE_URL", $BaseUrl, "User")
$env:OPENSKY_CUSTOM_API_KEY = "antigravity"
$env:OPENSKY_CUSTOM_BASE_URL = $BaseUrl

$OpenskyDir = Join-Path $env:APPDATA "Opensky"
$PrefPath = Join-Path $OpenskyDir "preferences.json"
if (-not (Test-Path $OpenskyDir)) { New-Item -ItemType Directory -Force -Path $OpenskyDir | Out-Null }

if (Test-Path $PrefPath) {
    $prefs = Get-Content $PrefPath -Raw | ConvertFrom-Json
} else {
    $prefs = [PSCustomObject]@{ onboarded = $true; language = "en" }
}
$prefs | Add-Member -NotePropertyName "provider" -NotePropertyValue "custom" -Force
$prefs | Add-Member -NotePropertyName "customBaseUrl" -NotePropertyValue $BaseUrl -Force
$prefs | Add-Member -NotePropertyName "shareControls" -NotePropertyValue $false -Force
$prefs | Add-Member -NotePropertyName "pointerMode" -NotePropertyValue "controller" -Force
if (-not $prefs.models) {
    $prefs | Add-Member -NotePropertyName "models" -NotePropertyValue ([PSCustomObject]@{}) -Force
}
$prefs.models | Add-Member -NotePropertyName "custom" -NotePropertyValue $Model -Force

$utf8NoBom = New-Object System.Text.UTF8Encoding $false
[System.IO.File]::WriteAllText($PrefPath, ($prefs | ConvertTo-Json -Depth 10 -Compress), $utf8NoBom)
Write-Host "[ok] Configured Opensky ($PrefPath) -> $BaseUrl ($Model)" -ForegroundColor Green

# 6. Optional Local Whisper Server (Port 8178) for Opensky Mic Button
$WhisperScript = Join-Path $RepoDir "whisper_server.py"
$VoiceVenv = Join-Path $RepoDir ".venv"
$VoicePy = $PythonExe
$VoicePyW = $PythonW

if ($InstallVoice) {
    Write-Host "[+] Installing local Whisper dependencies into .venv..." -ForegroundColor Yellow
    if (-not (Test-Path $VoiceVenv)) {
        & $PythonExe -m venv $VoiceVenv
    }
    $VoicePy = Join-Path $VoiceVenv "Scripts\python.exe"
    $VoicePyW = Join-Path $VoiceVenv "Scripts\pythonw.exe"
    if (-not (Test-Path $VoicePyW)) { $VoicePyW = $VoicePy }
    & $VoicePy -m pip install -q faster-whisper fastapi uvicorn python-multipart
}

$hasWhisperDeps = $false
try {
    $chk = & $VoicePy -c "import faster_whisper, fastapi, uvicorn, multipart; print('OK')" 2>$null
    if ($chk -eq "OK") { $hasWhisperDeps = $true }
} catch {}

if ($hasWhisperDeps -and (Test-Path $WhisperScript)) {
    Get-CimInstance Win32_Process | Where-Object { $_.Name -like "python*" -and $_.CommandLine -like "*whisper_server.py*" } | ForEach-Object {
        Stop-Process -Id $_.ProcessId -Force -ErrorAction SilentlyContinue
    }
    $WhisperVbs = Join-Path $StartupDir "opensky-whisper.vbs"
    $wvbs = @"
Set WshShell = CreateObject("WScript.Shell")
WshShell.Run """$VoicePyW"" ""$WhisperScript""", 0, False
"@
    $wvbs | Out-File -Encoding ASCII $WhisperVbs
    Invoke-CimMethod -ClassName Win32_Process -MethodName Create -Arguments @{
        CommandLine = "`"$VoicePyW`" `"$WhisperScript`""
        CurrentDirectory = $RepoDir
    } | Out-Null
    Write-Host "[ok] Local Whisper STT server started on http://127.0.0.1:8178" -ForegroundColor Green
} else {
    Write-Host "[i] Whisper server skipped (run with -InstallVoice to enable Opensky offline mic)" -ForegroundColor Cyan
}

# 7. Launch / Restart Opensky if installed
$OpenskyExe = Join-Path $env:LOCALAPPDATA "Programs\opensky\Opensky.exe"
if (Test-Path $OpenskyExe) {
    Get-Process -Name "Opensky" -ErrorAction SilentlyContinue | Stop-Process -Force -ErrorAction SilentlyContinue
    Start-Sleep -Milliseconds 400
    $launchCmd = "cmd.exe /c set `"OPENSKY_CUSTOM_API_KEY=antigravity`" & set `"OPENSKY_CUSTOM_BASE_URL=$BaseUrl`" & start `"`" `"$OpenskyExe`""
    Invoke-CimMethod -ClassName Win32_Process -MethodName Create -Arguments @{ CommandLine = $launchCmd } | Out-Null
    Write-Host "[ok] Launched Opensky.exe!" -ForegroundColor Green
} else {
    Write-Host "[i] Opensky.exe not found at $OpenskyExe — install Opensky and launch it anytime." -ForegroundColor Yellow
}

Write-Host ""
Write-Host "Setup complete! Proxy: $BaseUrl | Model: $Model" -ForegroundColor Green
