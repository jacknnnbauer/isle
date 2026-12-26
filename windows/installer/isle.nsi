; Per-user installer, no administrator rights needed.
; Usage: makensis /DVERSION=x.y.z /DCRT=<VC redist x64 CRT folder> /DOUT=<output exe> isle.nsi
Unicode true
!include "MUI2.nsh"
!include "FileFunc.nsh"

!define APP_ID "io.github.jacknnnbauer.isle"
!define RELEASE "..\..\build\windows\x64\runner\Release"
!define UNINST_KEY "Software\Microsoft\Windows\CurrentVersion\Uninstall\${APP_ID}"

Name "$(APP_NAME)"
OutFile "${OUT}"
InstallDir "$LOCALAPPDATA\Programs\Isle"
InstallDirRegKey HKCU "Software\${APP_ID}" "InstallDir"
RequestExecutionLevel user
SetCompressor /SOLID lzma
ManifestDPIAware true
BrandingText "Isle ${VERSION}"
VIProductVersion "${VERSION}.0"
VIAddVersionKey /LANG=0 "ProductName" "Isle"
VIAddVersionKey /LANG=0 "FileDescription" "Isle Setup"
VIAddVersionKey /LANG=0 "FileVersion" "${VERSION}"
VIAddVersionKey /LANG=0 "ProductVersion" "${VERSION}"
VIAddVersionKey /LANG=0 "LegalCopyright" "jacknnnbauer"

!define MUI_ICON "..\runner\resources\app_icon.ico"
!define MUI_UNICON "..\runner\resources\app_icon.ico"
!define MUI_ABORTWARNING
!define MUI_FINISHPAGE_RUN "$INSTDIR\Isle.exe"
!insertmacro MUI_PAGE_DIRECTORY
!insertmacro MUI_PAGE_INSTFILES
!insertmacro MUI_PAGE_FINISH
!insertmacro MUI_UNPAGE_CONFIRM
!insertmacro MUI_UNPAGE_INSTFILES
!insertmacro MUI_LANGUAGE "SimpChinese"
!insertmacro MUI_LANGUAGE "English"

LangString APP_NAME ${LANG_SIMPCHINESE} "声屿"
LangString APP_NAME ${LANG_ENGLISH} "Isle"
LangString RUNNING ${LANG_SIMPCHINESE} "声屿正在运行，请先关闭它，再点“重试”。"
LangString RUNNING ${LANG_ENGLISH} "Isle is running. Close it, then click Retry."

; The app holds this mutex while it runs (see runner/main.cpp).
!macro WaitClosed
  ${Do}
    System::Call 'kernel32::OpenMutexW(i 0x100000, i 0, w "${APP_ID}") p .r0'
    ${If} $0 P= 0
      ${ExitDo}
    ${EndIf}
    System::Call 'kernel32::CloseHandle(p r0)'
    MessageBox MB_RETRYCANCEL|MB_ICONEXCLAMATION "$(RUNNING)" /SD IDCANCEL IDRETRY +2
    Abort
  ${Loop}
!macroend

; Only what the installer put there; anything else in the folder stays.
!macro RemoveFiles
  Delete "$INSTDIR\Isle.exe"
  Delete "$INSTDIR\*.dll"
  Delete "$INSTDIR\native_assets.json"
  Delete "$INSTDIR\THIRD_PARTY.txt"
  RMDir /r "$INSTDIR\data"
!macroend

Section
  !insertmacro WaitClosed
  ${If} ${FileExists} "$INSTDIR\Isle.exe"
    !insertmacro RemoveFiles
  ${EndIf}
  SetOutPath "$INSTDIR"
  File /r "${RELEASE}\*"
  File "${CRT}\msvcp140.dll"
  File "${CRT}\vcruntime140.dll"
  File "${CRT}\vcruntime140_1.dll"
  File "THIRD_PARTY.txt"
  WriteUninstaller "$INSTDIR\uninstall.exe"
  CreateShortcut "$SMPROGRAMS\$(APP_NAME).lnk" "$INSTDIR\Isle.exe"
  CreateShortcut "$DESKTOP\$(APP_NAME).lnk" "$INSTDIR\Isle.exe"
  WriteRegStr HKCU "Software\${APP_ID}" "InstallDir" "$INSTDIR"
  WriteRegStr HKCU "${UNINST_KEY}" "DisplayName" "$(APP_NAME)"
  WriteRegStr HKCU "${UNINST_KEY}" "DisplayVersion" "${VERSION}"
  WriteRegStr HKCU "${UNINST_KEY}" "DisplayIcon" "$INSTDIR\Isle.exe"
  WriteRegStr HKCU "${UNINST_KEY}" "Publisher" "jacknnnbauer"
  WriteRegStr HKCU "${UNINST_KEY}" "UninstallString" '"$INSTDIR\uninstall.exe"'
  WriteRegStr HKCU "${UNINST_KEY}" "QuietUninstallString" '"$INSTDIR\uninstall.exe" /S'
  WriteRegDWORD HKCU "${UNINST_KEY}" "NoModify" 1
  WriteRegDWORD HKCU "${UNINST_KEY}" "NoRepair" 1
  ${GetSize} "$INSTDIR" "/S=0K" $0 $1 $2
  WriteRegDWORD HKCU "${UNINST_KEY}" "EstimatedSize" $0
SectionEnd

; Subscriptions, progress and downloads live in %APPDATA% and are kept.
Section "Uninstall"
  !insertmacro WaitClosed
  !insertmacro RemoveFiles
  Delete "$INSTDIR\uninstall.exe"
  RMDir "$INSTDIR"
  Delete "$SMPROGRAMS\声屿.lnk"
  Delete "$DESKTOP\声屿.lnk"
  Delete "$SMPROGRAMS\Isle.lnk"
  Delete "$DESKTOP\Isle.lnk"
  DeleteRegKey HKCU "${UNINST_KEY}"
  DeleteRegKey HKCU "Software\${APP_ID}"
SectionEnd
