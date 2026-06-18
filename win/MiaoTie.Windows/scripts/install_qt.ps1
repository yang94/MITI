# ============================================================
#  Qt 6.8.0 Auto Installer for Windows
#  Usage: powershell -File install_qt.ps1
# ============================================================
[Console]::OutputEncoding = [Text.Encoding]::UTF8

Write-Host "========================================" -ForegroundColor Cyan
Write-Host "  Qt 6.8.0 Auto Installer" -ForegroundColor Cyan
Write-Host "========================================" -ForegroundColor Cyan

$QtVersion = "6.8.0"
$QtInstallRoot = "C:\Qt"
$QtExePath = "$QtInstallRoot\$QtVersion\msvc2022_64\bin\qmake.exe"

# Check if already installed
if (Test-Path $QtExePath) {
    Write-Host "`n  [OK] Qt already installed: $QtInstallRoot\$QtVersion\msvc2022_64" -ForegroundColor Green
    Write-Host "  [Tip] Run: scripts\build.bat" -ForegroundColor White
    exit 0
}

# ---- Method 1: aqtinstall (needs Python/pip) ----
function Try-AqtInstall {
    Write-Host "`n[Method 1] Trying aqtinstall (pip)..." -ForegroundColor Yellow
    
    # Check if pip exists
    $hasPip = $false
    try {
        $null = Get-Command pip -ErrorAction Stop
        $hasPip = $true
    } catch {
        Write-Host "  [SKIP] Python/pip not found on this system" -ForegroundColor Yellow
        return $false
    }
    
    Write-Host "  Found pip, installing aqtinstall..." -ForegroundColor Gray
    try {
        pip install aqtinstall 2>&1 | Out-Null
        if ($LASTEXITCODE -ne 0 -and $LASTEXITCODE) {
            throw "pip install failed"
        }
    } catch {
        Write-Host "  [FAIL] pip install aqtinstall failed: $_" -ForegroundColor Yellow
        return $false
    }
    
    # Refresh PATH to find aqt
    $env:Path = [Environment]::GetEnvironmentVariable("Path","Machine") + ";" + [Environment]::GetEnvironmentVariable("Path","User")
    
    # Try python -m aqt as fallback
    $aqtCmd = $null
    try {
        $null = Get-Command aqt -ErrorAction Stop
        $aqtCmd = "aqt"
    } catch {
        try {
            $null = Get-Command python -ErrorAction Stop
            $aqtCmd = "python -m aqt"
            Write-Host "  Using: python -m aqt" -ForegroundColor Gray
        } catch {
            Write-Host "  [FAIL] Cannot find aqt or python command" -ForegroundColor Yellow
            return $false
        }
    }
    
    Write-Host "  Downloading Qt $QtVersion MSVC 2022 64-bit (~2GB, please wait)..." -ForegroundColor Gray
    if ($aqtCmd -eq "aqt") {
        aqt install-qt windows desktop $QtVersion win64_msvc2022_64 -O $QtInstallRoot 2>&1
    } else {
        python -m aqt install-qt windows desktop $QtVersion win64_msvc2022_64 -O $QtInstallRoot 2>&1
    }
    
    if ($LASTEXITCODE -ne 0) {
        Write-Host "  [FAIL] aqt download failed" -ForegroundColor Yellow
        return $false
    }
    return $true
}

# ---- Method 2: Qt Online Installer (no Python needed) ----
function Try-OnlineInstaller {
    Write-Host "`n[Method 2] Trying Qt Online Installer (no Python needed)..." -ForegroundColor Yellow
    
    $InstallerFile = "qt-online-installer-windows-x64-online.exe"
    $InstallerPath = "$env:TEMP\$InstallerFile"
    
    # Multiple download sources (faster mirror first for Chinese users)
    $urls = @(
        "https://mirrors.aliyun.com/qt/official_releases/online_installers/$InstallerFile",
        "https://mirrors.tuna.tsinghua.edu.cn/qt/official_releases/online_installers/$InstallerFile",
        "https://download.qt.io/official_releases/online_installers/$InstallerFile"
    )
    
    $downloaded = $false
    foreach ($url in $urls) {
        Write-Host "  Trying: $url" -ForegroundColor Gray
        try {
            [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
            $wc = New-Object Net.WebClient
            $wc.DownloadFile($url, $InstallerPath)
            if ((Get-Item $InstallerPath).Length -gt 1000000) {
                Write-Host "  [OK] Downloaded (~$([math]::Round((Get-Item $InstallerPath).Length/1MB, 1))MB)" -ForegroundColor Green
                $downloaded = $true
                break
            }
        } catch {
            Write-Host "  [RETRY] Failed: $_" -ForegroundColor Yellow
        }
    }
    
    if (-not $downloaded) {
        Write-Host "  [FAIL] Cannot download from any source. Please check network." -ForegroundColor Red
        return $false
    }
    
    $QtComponent = "qt.qt6.680.win64_msvc2022_64"
    
    Write-Host "`n  Installing Qt (~2GB). This will take 10-20 minutes." -ForegroundColor Yellow
    Write-Host "  DO NOT close this window." -ForegroundColor Yellow
    Write-Host ""
    
    $installArgs = @(
        "--daemon",
        "--no-default-installations",
        "--root", $QtInstallRoot,
        "install", $QtComponent
    )
    
    $process = Start-Process -FilePath $InstallerPath -ArgumentList $installArgs -Wait -NoNewWindow -PassThru
    
    # Clean up installer
    Remove-Item $InstallerPath -ErrorAction SilentlyContinue
    
    if ($process.ExitCode -ne 0) {
        Write-Host "  [FAIL] Qt installer exit code: $($process.ExitCode)" -ForegroundColor Red
        return $false
    }
    return $true
}

# ---- Method 3: Manual instructions ----
function Show-ManualInstructions {
    Write-Host "`n========================================" -ForegroundColor Cyan
    Write-Host "  Manual Qt Installation" -ForegroundColor Cyan
    Write-Host "========================================" -ForegroundColor Cyan
    Write-Host ""
    Write-Host "  Auto-install failed. Please install Qt manually:" -ForegroundColor White
    Write-Host ""
    Write-Host "  1. Open: https://www.qt.io/download-open-source" -ForegroundColor Yellow
    Write-Host "  2. Download Qt Online Installer for Windows" -ForegroundColor White
    Write-Host "  3. Select: Qt 6.8.0 > MSVC 2022 64-bit" -ForegroundColor White
    Write-Host "  4. Install to: C:\Qt" -ForegroundColor White
    Write-Host "  5. Then re-run: scripts\build.bat" -ForegroundColor White
    Write-Host ""
    Start-Process "https://www.qt.io/download-open-source"
    Write-Host "  [Tip] Browser opened. If not, visit the URL manually." -ForegroundColor Gray
}

# ---- Main ----
$success = $false

if (-not $success) {
    $success = Try-AqtInstall
}

if (-not $success) {
    $success = Try-OnlineInstaller
}

if (Test-Path $QtExePath) {
    Write-Host "`n========================================" -ForegroundColor Green
    Write-Host "  Qt Installed Successfully!" -ForegroundColor Green
    Write-Host "  Path: $QtInstallRoot\$QtVersion\msvc2022_64" -ForegroundColor White
    Write-Host "========================================" -ForegroundColor Green
    Write-Host "`n  Next: run scripts\build.bat" -ForegroundColor Cyan
    exit 0
} else {
    Write-Host "`n  [FAIL] Qt auto-install failed." -ForegroundColor Red
    Write-Host ""
    Show-ManualInstructions
    exit 1
}
