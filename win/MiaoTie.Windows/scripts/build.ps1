# ============================================================
#  MiaoTie Windows Build Script
#  Usage: build.bat  or  .\scripts\build.ps1 [-Installer]
# ============================================================
param(
    [switch]$Debug,
    [switch]$Installer
)

$ErrorActionPreference = "Stop"
$ScriptDir = Split-Path -Parent $MyInvocation.MyCommand.Path
$ProjectRoot = Resolve-Path "$ScriptDir\.."
$BuildDir = "$ProjectRoot\build"
$OutDir = "$ProjectRoot\out"

Write-Host "========================================" -ForegroundColor Cyan
Write-Host "  MiaoTie - Windows Build Tool           " -ForegroundColor Cyan
Write-Host "========================================" -ForegroundColor Cyan

# ---- Step 1: Check Prerequisites ----
Write-Host "`n[1/6] Checking prerequisites..." -ForegroundColor Yellow

# Find VS 2022 or Build Tools
$VsWhere = "${env:ProgramFiles(x86)}\Microsoft Visual Studio\Installer\vswhere.exe"
$VsPath = ""
if (Test-Path $VsWhere) {
    $VsPath = & $VsWhere -latest -property installationPath 2>$null
}

if ($VsPath) {
    Write-Host "  [OK] Visual Studio found: $VsPath" -ForegroundColor Green
} else {
    Write-Host "  [WARN] Visual Studio not found via vswhere, trying PATH..." -ForegroundColor Yellow
}

# Find Qt
$QtVersions = @("6.8", "6.7", "6.6", "6.5")
$QtRoot = $null
foreach ($ver in $QtVersions) {
    $testPaths = @(
        "C:\Qt\$ver\msvc2022_64",
        "C:\Qt\$ver\msvc2019_64",
        "D:\Qt\$ver\msvc2022_64"
    )
    foreach ($p in $testPaths) {
        if (Test-Path "$p\bin\qmake.exe") {
            $QtRoot = $p
            break
        }
    }
    if ($QtRoot) { break }
}

if (-not $QtRoot) {
    Write-Host "`n  [WARN] Qt 6.5+ not found!" -ForegroundColor Yellow
    Write-Host "  [INFO] Launching Qt auto-installer..." -ForegroundColor Cyan
    
    $InstallScript = "$ProjectRoot\scripts\install_qt.ps1"
    if (Test-Path $InstallScript) {
        & powershell -ExecutionPolicy Bypass -File $InstallScript
        # Re-check after install
        $QtRoot = $null
        foreach ($ver in $QtVersions) {
            $testPaths = @(
                "C:\Qt\$ver\msvc2022_64",
                "C:\Qt\$ver\msvc2019_64",
                "D:\Qt\$ver\msvc2022_64"
            )
            foreach ($p in $testPaths) {
                if (Test-Path "$p\bin\qmake.exe") {
                    $QtRoot = $p
                    break
                }
            }
            if ($QtRoot) { break }
        }
    }
    
    if (-not $QtRoot) {
        Write-Host "`n  [ERROR] Qt installation failed." -ForegroundColor Red
        Write-Host "  Please install manually: https://www.qt.io/download-open-source" -ForegroundColor White
        Write-Host "  Required: Qt 6.8.0 > MSVC 2022 64-bit`n" -ForegroundColor Yellow
        exit 1
    }
}

Write-Host "  [OK] Qt found: $QtRoot" -ForegroundColor Green
$QtBinDir = "$QtRoot\bin"

# Find NSIS (for installer)
$NSIS = $null
$nsisPaths = @(
    "${env:ProgramFiles}\NSIS\makensis.exe",
    "${env:ProgramFiles(x86)}\NSIS\makensis.exe"
)
foreach ($p in $nsisPaths) {
    if (Test-Path $p) { $NSIS = $p; break }
}

# ---- Step 2: Configure CMake ----
Write-Host "`n[2/6] Configuring CMake..." -ForegroundColor Yellow

$BuildType = if ($Debug) { "Debug" } else { "Release" }
Remove-Item -Recurse -Force $BuildDir -ErrorAction SilentlyContinue
New-Item -ItemType Directory -Force $BuildDir | Out-Null

Push-Location $BuildDir
try {
    $cmakeArgs = @(
        "..",
        "-G", "Visual Studio 17 2022",
        "-A", "x64",
        "-DCMAKE_BUILD_TYPE=$BuildType",
        "-DCMAKE_PREFIX_PATH=$QtRoot"
    )
    
    & cmake @cmakeArgs 2>&1
    if ($LASTEXITCODE -ne 0) {
        Write-Host "  [ERROR] CMake configuration failed!" -ForegroundColor Red
        exit 1
    }
    Write-Host "  [OK] CMake configured successfully" -ForegroundColor Green

    # ---- Step 3: Build ----
    Write-Host "`n[3/6] Building MiaoTie.exe ($BuildType)..." -ForegroundColor Yellow
    
    & cmake --build . --config $BuildType --parallel 2>&1
    if ($LASTEXITCODE -ne 0) {
        Write-Host "  [ERROR] Build failed!" -ForegroundColor Red
        exit 1
    }
    Write-Host "  [OK] Build succeeded!" -ForegroundColor Green
} finally {
    Pop-Location
}

# ---- Step 4: Deploy Qt Dependencies ----
Write-Host "`n[4/6] Deploying Qt dependencies..." -ForegroundColor Yellow

$ExePath = "$BuildDir\$BuildType\MiaoTie.exe"
if (-not (Test-Path $ExePath)) {
    Write-Host "  [ERROR] MiaoTie.exe not found at: $ExePath" -ForegroundColor Red
    exit 1
}

# Create output directory
Remove-Item -Recurse -Force $OutDir -ErrorAction SilentlyContinue
New-Item -ItemType Directory -Force "$OutDir\MiaoTie" | Out-Null

# Copy the exe
Copy-Item $ExePath "$OutDir\MiaoTie\MiaoTie.exe"

# Run windeployqt
$Windeployqt = "$QtBinDir\windeployqt.exe"
if (Test-Path $Windeployqt) {
    & $Windeployqt --$BuildType "$OutDir\MiaoTie\MiaoTie.exe" 2>&1
    Write-Host "  [OK] Qt dependencies deployed" -ForegroundColor Green
} else {
    Write-Host "  [WARN] windeployqt not found, skipping dependency deployment" -ForegroundColor Yellow
}

# Copy resources
if (Test-Path "$ProjectRoot\resources") {
    Copy-Item -Recurse "$ProjectRoot\resources\*" "$OutDir\MiaoTie\" -ErrorAction SilentlyContinue
}

# ---- Step 5: Create Shortcut (optional) ----
Write-Host "`n[5/6] Creating launcher..." -ForegroundColor Yellow

# Create a run.bat for convenience
@"
@echo off
start "" "%~dp0MiaoTie.exe"
"@ | Out-File -FilePath "$OutDir\MiaoTie\run.bat" -Encoding ASCII

Write-Host "  [OK] Output: $OutDir\MiaoTie\" -ForegroundColor Green

# ---- Step 6: Create Installer (optional) ----
if ($Installer) {
    Write-Host "`n[6/6] Creating installer..." -ForegroundColor Yellow
    
    if ($NSIS) {
        $NsisScript = "$ProjectRoot\scripts\installer.nsi"
        if (Test-Path $NsisScript) {
            & $NSIS "/DPRODUCT_DIR=$OutDir\MiaoTie" "/DOUT_DIR=$OutDir" $NsisScript 2>&1
            if ($LASTEXITCODE -eq 0) {
                Write-Host "  [OK] Installer created: $OutDir\MiaoTie_Setup.exe" -ForegroundColor Green
            } else {
                Write-Host "  [WARN] NSIS error, but files are ready in out\MiaoTie\" -ForegroundColor Yellow
            }
        }
    } else {
        Write-Host "  [INFO] NSIS not installed. Portable version is ready in out\MiaoTie\" -ForegroundColor Yellow
        Write-Host "  To create installer, install NSIS: winget install NSIS.NSIS" -ForegroundColor White
    }
} else {
    Write-Host "`n[6/6] Skipping installer (use -Installer flag to create setup.exe)" -ForegroundColor Yellow
}

# ---- Summary ----
Write-Host "`n========================================" -ForegroundColor Cyan
Write-Host "  Build Complete!                       " -ForegroundColor Cyan
Write-Host "========================================" -ForegroundColor Cyan
Write-Host "  Output:  $OutDir\MiaoTie\MiaoTie.exe" -ForegroundColor White
Write-Host "  Portable: $OutDir\MiaoTie\" -ForegroundColor White
if ($Installer -and $NSIS) {
    Write-Host "  Setup:   $OutDir\MiaoTie_Setup.exe" -ForegroundColor White
}
Write-Host "`n  To create an installer next time:" -ForegroundColor Cyan
Write-Host "    .\scripts\build.ps1 -Installer" -ForegroundColor White
Write-Host ""
