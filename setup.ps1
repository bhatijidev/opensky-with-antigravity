param(
    [int]$Port = 8877,
    [string]$Model = "gemini-3-flash",
    [switch]$InstallVoice,
    [switch]$SkipOpenskyInstall,
    [switch]$SkipAuthWait,
    [switch]$CheckOnly
)

$ErrorActionPreference = "Stop"
$RepoDir = $PSScriptRoot
if (-not $RepoDir) { $RepoDir = (Get-Location).Path }

$BaseUrl = "http://127.0.0.1:$Port/v1"
$HealthUrl = "http://127.0.0.1:$Port/health"
$AccountsUrl = "http://127.0.0.1:$Port/accounts"
$WhisperHealthUrl = "http://127.0.0.1:8178/health"
$OpenskyExe = Join-Path $env:LOCALAPPDATA "Programs\opensky\Opensky.exe"
$StartupDir = Join-Path $env:APPDATA "Microsoft\Windows\Start Menu\Programs\Startup"
$ProxyScript = Join-Path $RepoDir "antigravity_proxy.py"
$WhisperScript = Join-Path $RepoDir "whisper_server.py"
$TokenDir = Join-Path $env:USERPROFILE ".gemini\antigravity-cli"
$TokenFile = Join-Path $TokenDir "antigravity-oauth-token"
$AccountsFile = Join-Path $TokenDir "accounts.json"

function Refresh-Path {
    $machine = [Environment]::GetEnvironmentVariable("PATH", "Machine")
    $user = [Environment]::GetEnvironmentVariable("PATH", "User")
    $env:PATH = (@($machine, $user) | Where-Object { $_ }) -join ";"
}

function Add-UserPath([string]$Dir) {
    $userPath = [Environment]::GetEnvironmentVariable("PATH", "User")
    if (-not $userPath) { $userPath = "" }
    if (($userPath -split ";") -notcontains $Dir) {
        $next = if ($userPath) { "$userPath;$Dir" } else { $Dir }
        [Environment]::SetEnvironmentVariable("PATH", $next, "User")
    }
    if (($env:PATH -split ";") -notcontains $Dir) {
        $env:PATH = "$env:PATH;$Dir"
    }
}

function Test-UrlOk([string]$Url) {
    try {
        $res = Invoke-RestMethod -Uri $Url -TimeoutSec 2
        return ($res.status -eq "ok")
    } catch {
        return $false
    }
}

function Get-PythonPath {
    $cmd = Get-Command python -ErrorAction SilentlyContinue
    if ($cmd) { return $cmd.Source }
    foreach ($candidate in @(
        (Join-Path $env:LOCALAPPDATA "Programs\Python\Python312\python.exe"),
        (Join-Path $env:LOCALAPPDATA "Programs\Python\Python311\python.exe"),
        (Join-Path $env:LOCALAPPDATA "Programs\Python\Python313\python.exe")
    )) {
        if (Test-Path $candidate) { return $candidate }
    }
    return $null
}

function Test-AntigravityAuth([string]$PythonExe) {
    if ((Test-Path $TokenFile) -or (Test-Path $AccountsFile)) { return $true }
    if (-not $PythonExe) { return $false }
    try {
        $check = & $PythonExe -c "import sys; sys.path.insert(0, r'$RepoDir'); import antigravity_proxy as p; print('OK' if p._read_token_from_disk() else 'NONE')" 2>$null
        return ($check -eq "OK")
    } catch {
        return $false
    }
}

Write-Host "============================================================" -ForegroundColor Cyan
Write-Host "   Opensky + Antigravity Autonomous Setup (Windows)         " -ForegroundColor Cyan
Write-Host "============================================================" -ForegroundColor Cyan

if ($CheckOnly) {
    $py = Get-PythonPath
    $agy = Get-Command agy -ErrorAction SilentlyContinue
    $summary = [ordered]@{
        mode            = "check_only"
        python          = if ($py) { $py } else { "missing" }
        agy             = if ($agy) { $agy.Source } else { "missing" }
        opensky         = if (Test-Path $OpenskyExe) { $OpenskyExe } else { "missing" }
        auth            = if (Test-AntigravityAuth $py) { "ready" } else { "needs_login" }
        proxy_running   = (Test-UrlOk $HealthUrl)
        whisper_running = (Test-UrlOk $WhisperHealthUrl)
        base_url        = $BaseUrl
        model           = $Model
    }
    Write-Host "=== SETUP_SUMMARY_JSON ==="
    Write-Host ($summary | ConvertTo-Json -Depth 4)
    exit 0
}

# 1. Check / Auto-install Python 3.11+
$PythonExe = Get-PythonPath
if (-not $PythonExe) {
    $winget = Get-Command winget -ErrorAction SilentlyContinue
    if (-not $winget) {
        throw "Python 3.11+ not found and winget is unavailable. Install Python 3.11+ manually and re-run setup.ps1."
    }
    Write-Host "[+] Installing Python 3.11 via winget..." -ForegroundColor Yellow
    winget install -e --id Python.Python.3.11 --silent --accept-package-agreements --accept-source-agreements
    Refresh-Path
    $PythonExe = Get-PythonPath
    if (-not $PythonExe) {
        throw "Python installation finished but python.exe was not found. Restart shell or add Python to PATH, then re-run."
    }
}
$PythonW = Join-Path (Split-Path $PythonExe) "pythonw.exe"
if (-not (Test-Path $PythonW)) { $PythonW = $PythonExe }
Write-Host "[ok] Python: $PythonExe" -ForegroundColor Green

# 2. Check / Auto-install Antigravity CLI (agy)
$AgyBin = Join-Path $env:LOCALAPPDATA "agy\bin"
if (Test-Path (Join-Path $AgyBin "agy.exe")) { Add-UserPath $AgyBin }
$AgyCmd = Get-Command agy -ErrorAction SilentlyContinue
if (-not $AgyCmd) {
    Write-Host "[+] Installing Antigravity CLI (agy)..." -ForegroundColor Yellow
    irm https://antigravity.google/cli/install.ps1 | iex
    if (Test-Path (Join-Path $AgyBin "agy.exe")) { Add-UserPath $AgyBin }
    Refresh-Path
    $AgyCmd = Get-Command agy -ErrorAction SilentlyContinue
}
if ($AgyCmd) {
    Write-Host "[ok] agy: $($AgyCmd.Source)" -ForegroundColor Green
} else {
    Write-Host "[i] agy not on PATH yet — continuing with proxy OAuth login support." -ForegroundColor Yellow
}

# 3. Check / Auto-install official unmodified Opensky from GitHub Releases
if (-not (Test-Path $OpenskyExe) -and -not $SkipOpenskyInstall) {
    Write-Host "[+] Downloading latest official Opensky release for Windows..." -ForegroundColor Yellow
    $headers = @{ "User-Agent" = "opensky-with-antigravity" }
    $release = Invoke-RestMethod -Uri "https://api.github.com/repos/saadkamal/opensky/releases/latest" -Headers $headers -TimeoutSec 20
    $asset = $release.assets | Where-Object { $_.name -match '^Opensky-.*-win-x64-Setup\.exe$' } | Select-Object -First 1
    if (-not $asset) {
        throw "Could not find Windows x64 installer asset in saadkamal/opensky latest release ($($release.tag_name))."
    }
    $tmpDir = Join-Path $env:TEMP "opensky-installer"
    if (-not (Test-Path $tmpDir)) { New-Item -ItemType Directory -Force -Path $tmpDir | Out-Null }
    $setupPath = Join-Path $tmpDir $asset.name
    Invoke-WebRequest -Uri $asset.browser_download_url -OutFile $setupPath -Headers $headers -UseBasicParsing

    $sumAsset = $release.assets | Where-Object { $_.name -eq "SHA256SUMS" } | Select-Object -First 1
    if ($sumAsset) {
        $sumPath = Join-Path $tmpDir "SHA256SUMS"
        Invoke-WebRequest -Uri $sumAsset.browser_download_url -OutFile $sumPath -Headers $headers -UseBasicParsing
        $line = Get-Content $sumPath | Where-Object { $_ -match [regex]::Escape($asset.name) } | Select-Object -First 1
        if ($line) {
            $expected = ($line.Trim() -split '\s+')[0].ToUpper()
            $actual = (Get-FileHash -Path $setupPath -Algorithm SHA256).Hash.ToUpper()
            if ($expected -ne $actual) {
                Remove-Item $setupPath -Force -ErrorAction SilentlyContinue
                throw "SHA-256 mismatch for $($asset.name): expected $expected, got $actual"
            }
            Write-Host "[ok] Verified SHA-256 for $($asset.name)" -ForegroundColor Green
        }
    }

    Write-Host "[+] Installing $($asset.name) silently (unmodified)..." -ForegroundColor Yellow
    $proc = Start-Process -FilePath $setupPath -ArgumentList "/S" -Wait -PassThru
    if ($proc.ExitCode -ne 0) {
        throw "Opensky installer exited with code $($proc.ExitCode)."
    }
    Remove-Item $tmpDir -Recurse -Force -ErrorAction SilentlyContinue
}
if (Test-Path $OpenskyExe) {
    Write-Host "[ok] Opensky: $OpenskyExe" -ForegroundColor Green
} else {
    Write-Host "[i] Opensky.exe not installed yet." -ForegroundColor Yellow
}

# 4. Ensure at least one OAuth account exists
$hasAuth = Test-AntigravityAuth $PythonExe
$authStatus = if ($hasAuth) { "ready" } else { "needs_login" }
if (-not $hasAuth) {
    if ($SkipAuthWait) {
        Write-Host "[!] No Antigravity account found (-SkipAuthWait set; user must run add-account.bat)." -ForegroundColor Yellow
    } else {
        Write-Host "[!] No Antigravity account found. Launching browser login..." -ForegroundColor Yellow
        & $PythonExe $ProxyScript --add-account
        $hasAuth = Test-AntigravityAuth $PythonExe
        $authStatus = if ($hasAuth) { "ready" } else { "needs_login" }
    }
}

# 5. Start detached Antigravity Proxy via WMI + Windows Startup VBS
Get-CimInstance Win32_Process | Where-Object { $_.Name -like "python*" -and $_.CommandLine -like "*antigravity_proxy.py*" } | ForEach-Object {
    Stop-Process -Id $_.ProcessId -Force -ErrorAction SilentlyContinue
}
Start-Sleep -Milliseconds 400

if (-not (Test-Path $StartupDir)) { New-Item -ItemType Directory -Force -Path $StartupDir | Out-Null }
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
    if (Test-UrlOk $HealthUrl) { $proxyReady = $true; break }
}
if (-not $proxyReady) {
    throw "Antigravity Proxy did not respond at $HealthUrl"
}
Write-Host "[ok] Proxy UP at $BaseUrl" -ForegroundColor Green

# 6. Configure Opensky Environment Variables & preferences.json dynamically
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

# 7. Optional Local Whisper Server (Port 8178) for Opensky Mic Button
$VoiceVenv = Join-Path $RepoDir ".venv"
$VoicePy = $PythonExe
$VoicePyW = $PythonW
$whisperStatus = "skipped"

if ($InstallVoice) {
    Write-Host "[+] Installing local Whisper dependencies into .venv..." -ForegroundColor Yellow
    if (-not (Test-Path $VoiceVenv)) {
        & $PythonExe -m venv $VoiceVenv
    }
    $VoicePy = Join-Path $VoiceVenv "Scripts\python.exe"
    $VoicePyW = Join-Path $VoiceVenv "Scripts\pythonw.exe"
    if (-not (Test-Path $VoicePyW)) { $VoicePyW = $VoicePy }
    & $VoicePy -m pip install -q --upgrade pip
    & $VoicePy -m pip install -q faster-whisper fastapi uvicorn python-multipart
} elseif (Test-Path (Join-Path $VoiceVenv "Scripts\python.exe")) {
    $VoicePy = Join-Path $VoiceVenv "Scripts\python.exe"
    $VoicePyW = Join-Path $VoiceVenv "Scripts\pythonw.exe"
    if (-not (Test-Path $VoicePyW)) { $VoicePyW = $VoicePy }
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
    Start-Sleep -Milliseconds 300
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

    $whisperReady = $false
    for ($i = 0; $i -lt 25; $i++) {
        Start-Sleep -Seconds 1
        if (Test-UrlOk $WhisperHealthUrl) { $whisperReady = $true; break }
    }
    $whisperStatus = if ($whisperReady) { "ok" } else { "starting" }
    Write-Host "[ok] Local Whisper STT ($whisperStatus) at http://127.0.0.1:8178" -ForegroundColor Green
} else {
    Write-Host "[i] Whisper server skipped (pass -InstallVoice to enable Opensky offline mic)" -ForegroundColor Cyan
}

# 8. Launch / Restart Opensky cleanly (no console window)
$openskyRunning = $false
if (Test-Path $OpenskyExe) {
    Get-Process -Name "Opensky" -ErrorAction SilentlyContinue | Stop-Process -Force -ErrorAction SilentlyContinue
    Start-Sleep -Milliseconds 400
    $launchCmd = "cmd.exe /c set `"OPENSKY_CUSTOM_API_KEY=antigravity`" & set `"OPENSKY_CUSTOM_BASE_URL=$BaseUrl`" & start `"`" `"$OpenskyExe`""
    Invoke-CimMethod -ClassName Win32_Process -MethodName Create -Arguments @{ CommandLine = $launchCmd } | Out-Null
    Start-Sleep -Seconds 2
    $openskyRunning = [bool](Get-Process -Name "Opensky" -ErrorAction SilentlyContinue)
    Write-Host "[ok] Launched Opensky.exe (running: $openskyRunning)" -ForegroundColor Green
}

# 9. Count accounts if proxy exposes /accounts
$accountsCount = 0
try {
    $acc = Invoke-RestMethod -Uri $AccountsUrl -TimeoutSec 2
    if ($acc.accounts) { $accountsCount = @($acc.accounts).Count }
} catch {}

$summary = [ordered]@{
    status          = if ($proxyReady -and $authStatus -eq "ready") { "ready" } else { $authStatus }
    proxy           = if ($proxyReady) { "ok" } else { "error" }
    base_url        = $BaseUrl
    model           = $Model
    auth            = $authStatus
    accounts_count  = $accountsCount
    opensky         = if (Test-Path $OpenskyExe) { if ($openskyRunning) { "running" } else { "installed" } } else { "missing" }
    whisper         = $whisperStatus
    preferences     = $PrefPath
}
Write-Host ""
Write-Host "=== SETUP_SUMMARY_JSON ==="
Write-Host ($summary | ConvertTo-Json -Depth 4)
