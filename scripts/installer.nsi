; Per-user installer. Built by scripts/windows.sh, which passes VERSION.
Unicode true
SetCompressor /SOLID lzma
!include MUI2.nsh
!include LogicLib.nsh
!include WinVer.nsh
!include x64.nsh

!define APP "FarTools"
!define EXE "fartools.exe"
; Fixed on purpose: install and uninstall delete this whole folder.
!define DIR "$LOCALAPPDATA\Programs\${APP}"
!define RUN_KEY "Software\Microsoft\Windows\CurrentVersion\Run"
!define UNINSTALL_KEY "Software\Microsoft\Windows\CurrentVersion\Uninstall\${APP}"

Name "${APP}"
OutFile "..\target\FarTools-setup.exe"
RequestExecutionLevel user
AllowSkipFiles off
ShowInstDetails show

!define MUI_ICON "fartools.ico"
!define MUI_UNICON "fartools.ico"
!define MUI_FINISHPAGE_RUN "${DIR}\${EXE}"
!insertmacro MUI_PAGE_COMPONENTS
!insertmacro MUI_PAGE_INSTFILES
!insertmacro MUI_PAGE_FINISH
!insertmacro MUI_UNPAGE_CONFIRM
!insertmacro MUI_UNPAGE_INSTFILES
!insertmacro MUI_LANGUAGE "English"

; Ask instead of killing: a file operation may be in progress.
; Finds the app's message-only window (parent HWND_MESSAGE, -3).
!macro WaitForExit
  ${Do}
    FindWindow $0 "FarToolsHotkey" "" -3
    ${If} $0 = 0
      ${ExitDo}
    ${EndIf}
    MessageBox MB_RETRYCANCEL|MB_ICONEXCLAMATION "${APP} is running. Right-click its tray icon, choose Quit, then retry." /SD IDCANCEL IDRETRY +3
    SetErrorLevel 2
    Quit
  ${Loop}
!macroend

Function .onInit
  ${IfNot} ${RunningX64}
  ${OrIfNot} ${AtLeastWin10}
    MessageBox MB_ICONSTOP "${APP} needs 64-bit Windows 10 or 11." /SD IDOK
    SetErrorLevel 2
    Quit
  ${EndIf}
  StrCpy $INSTDIR "${DIR}"
FunctionEnd

Section "${APP}"
  SectionIn RO
  !insertmacro WaitForExit
  RMDir /r "${DIR}"
  SetOutPath "${DIR}"
  File /r /x vc_redist.x64.exe "..\target\windows-dist\*.*"

  DetailPrint "Installing Microsoft Visual C++ runtime..."
  File "/oname=$PLUGINSDIR\vc_redist.x64.exe" "..\target\windows-dist\vc_redist.x64.exe"
  ExecWait '"$PLUGINSDIR\vc_redist.x64.exe" /install /quiet /norestart' $0
  ; 1638: newer version present. 3010: installed, restart pending.
  ${If} $0 <> 0
  ${AndIf} $0 <> 1638
  ${AndIf} $0 <> 3010
    MessageBox MB_ICONEXCLAMATION "The Microsoft Visual C++ runtime was not installed (code $0). ${APP} may not start without it." /SD IDOK
  ${EndIf}

  CreateShortcut "$SMPROGRAMS\${APP}.lnk" "${DIR}\${EXE}"
  WriteUninstaller "${DIR}\uninstall.exe"
  WriteRegStr HKCU "${UNINSTALL_KEY}" "DisplayName" "${APP}"
  WriteRegStr HKCU "${UNINSTALL_KEY}" "DisplayVersion" "${VERSION}"
  WriteRegStr HKCU "${UNINSTALL_KEY}" "DisplayIcon" "${DIR}\uninstall.exe"
  WriteRegStr HKCU "${UNINSTALL_KEY}" "UninstallString" '"${DIR}\uninstall.exe"'
  WriteRegStr HKCU "${UNINSTALL_KEY}" "QuietUninstallString" '"${DIR}\uninstall.exe" /S'
  WriteRegDWORD HKCU "${UNINSTALL_KEY}" "NoModify" 1
  WriteRegDWORD HKCU "${UNINSTALL_KEY}" "NoRepair" 1
SectionEnd

Section /o "Start at login (hidden in tray)"
  WriteRegStr HKCU "${RUN_KEY}" "${APP}" '"${DIR}\${EXE}" --tray'
SectionEnd

Section "Uninstall"
  !insertmacro WaitForExit
  Delete "$SMPROGRAMS\${APP}.lnk"
  DeleteRegValue HKCU "${RUN_KEY}" "${APP}"
  DeleteRegKey HKCU "${UNINSTALL_KEY}"
  SetOutPath "$TEMP"
  RMDir /r "${DIR}"
SectionEnd
