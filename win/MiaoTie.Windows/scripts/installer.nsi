; ============================================================
;  MiaoTie (妙贴) - NSIS Installer Script
;  用法: makensis /DPRODUCT_DIR=out\MiaoTie /DOUT_DIR=out installer.nsi
; ============================================================

!ifndef PRODUCT_DIR
  !define PRODUCT_DIR "..\out\MiaoTie"
!endif
!ifndef OUT_DIR
  !define OUT_DIR "..\out"
!endif

; ---- General ----
Name "妙贴 MiaoTie"
OutFile "${OUT_DIR}\MiaoTie_Setup.exe"
InstallDir "$PROGRAMFILES64\MiaoTie"
InstallDirRegKey HKLM "Software\MiaoTie" "InstallDir"
RequestExecutionLevel admin

; ---- Modern UI ----
!include "MUI2.nsh"
!include "FileFunc.nsh"

!define MUI_ABORTWARNING
!define MUI_ICON "${PRODUCT_DIR}\resources\app.ico"
!define MUI_UNICON "${PRODUCT_DIR}\resources\app.ico"

!insertmacro MUI_PAGE_WELCOME
!insertmacro MUI_PAGE_LICENSE "..\LICENSE.txt"
!insertmacro MUI_PAGE_DIRECTORY
!insertmacro MUI_PAGE_INSTFILES
!insertmacro MUI_PAGE_FINISH

!insertmacro MUI_UNPAGE_CONFIRM
!insertmacro MUI_UNPAGE_INSTFILES

!insertmacro MUI_LANGUAGE "SimpChinese"
!insertmacro MUI_LANGUAGE "English"

; ---- Install Section ----
Section "MiaoTie" SecMain
  SetOutPath "$INSTDIR"
  
  ; Copy all files
  File /r "${PRODUCT_DIR}\*.*"
  
  ; Create start menu shortcuts
  CreateDirectory "$SMPROGRAMS\MiaoTie"
  CreateShortCut "$SMPROGRAMS\MiaoTie\MiaoTie.lnk" "$INSTDIR\MiaoTie.exe"
  CreateShortCut "$SMPROGRAMS\MiaoTie\Uninstall.lnk" "$INSTDIR\Uninstall.exe"
  
  ; Create desktop shortcut
  CreateShortCut "$DESKTOP\MiaoTie.lnk" "$INSTDIR\MiaoTie.exe"
  
  ; Write registry
  WriteRegStr HKLM "Software\MiaoTie" "InstallDir" "$INSTDIR"
  WriteRegStr HKLM "Software\MiaoTie" "Version" "1.0.0"
  
  ; Register uninstaller
  WriteRegStr HKLM "Software\Microsoft\Windows\CurrentVersion\Uninstall\MiaoTie" \
    "DisplayName" "妙贴 MiaoTie"
  WriteRegStr HKLM "Software\Microsoft\Windows\CurrentVersion\Uninstall\MiaoTie" \
    "UninstallString" "$INSTDIR\Uninstall.exe"
  WriteRegStr HKLM "Software\Microsoft\Windows\CurrentVersion\Uninstall\MiaoTie" \
    "DisplayIcon" "$INSTDIR\MiaoTie.exe"
  WriteRegStr HKLM "Software\Microsoft\Windows\CurrentVersion\Uninstall\MiaoTie" \
    "Publisher" "MiaoTie"
  WriteRegStr HKLM "Software\Microsoft\Windows\CurrentVersion\Uninstall\MiaoTie" \
    "DisplayVersion" "1.0.0"
  WriteRegDWORD HKLM "Software\Microsoft\Windows\CurrentVersion\Uninstall\MiaoTie" \
    "NoModify" 1
  WriteRegDWORD HKLM "Software\Microsoft\Windows\CurrentVersion\Uninstall\MiaoTie" \
    "NoRepair" 1
  
  ; Estimate size
  ${GetSize} "$INSTDIR" "/S=0K" $0 $1 $2
  IntFmt $0 "0x%08X" $0
  WriteRegDWORD HKLM "Software\Microsoft\Windows\CurrentVersion\Uninstall\MiaoTie" \
    "EstimatedSize" "$0"
  
  WriteUninstaller "$INSTDIR\Uninstall.exe"
SectionEnd

; ---- Uninstall Section ----
Section "Uninstall"
  ; Remove files
  RMDir /r "$INSTDIR"
  
  ; Remove shortcuts
  Delete "$SMPROGRAMS\MiaoTie\MiaoTie.lnk"
  Delete "$SMPROGRAMS\MiaoTie\Uninstall.lnk"
  RMDir "$SMPROGRAMS\MiaoTie"
  Delete "$DESKTOP\MiaoTie.lnk"
  
  ; Remove registry
  DeleteRegKey HKLM "Software\MiaoTie"
  DeleteRegKey HKLM "Software\Microsoft\Windows\CurrentVersion\Uninstall\MiaoTie"
SectionEnd
