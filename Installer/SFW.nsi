Unicode true
ManifestDPIAware true
ManifestSupportedOS Win10
RequestExecutionLevel admin
SetCompressor /SOLID lzma
SetCompressorDictSize 32
SetDateSave off
SetFont "Segoe UI" 9

!include MUI2.nsh
!include LogicLib.nsh
!include x64.nsh
!include WinVer.nsh

!define PRODUCT "sing-box-xuzhimo"
!define PRODUCT_ID "af734288-fa6a-5fde-82f7-6bf18e82de75"
!define APP_ID "io.xuzhimo.sfw"
!define APP_EXE "SFW-xuzhimo.exe"
!define LEGACY_APP_EXE "sing-box-xuzhimo.exe"
!define SERVICE_EXE "SFW.Service-xuzhimo.exe"
!define UNINSTALL_ROOT "Software\Microsoft\Windows\CurrentVersion\Uninstall"
!define UNINSTALL_KEY "${UNINSTALL_ROOT}\${PRODUCT_ID}"
!define UNINSTALL_EXE "Uninstall sing-box-xuzhimo.exe"
!define PROTOCOL "Software\Classes\sing-box-xuzhimo"
!define LEGACY_PROTOCOL "Software\Classes\sing-box"
!define PROFILE_PROGID "xuzhimo.SFW.Profile"
!define LEGACY_PROFILE_PROGID "sing-box-xuzhimo profile"
!define PROFILE "Software\Classes\${PROFILE_PROGID}"
!define LEGACY_PROFILE "Software\Classes\${LEGACY_PROFILE_PROGID}"
!define COMMAND '"$INSTDIR\${APP_EXE}" "%1"'
!define OLD_COMMAND '"$previousInstallDir\${LEGACY_APP_EXE}" "%1"'
!define OLD_PROFILE_COMMAND '$previousInstallDir\${LEGACY_APP_EXE} "%1"'
!define SOURCE "..\build\SFW-win-${ARCH}"
!define MUI_ICON "..\SFW\Assets\icon.ico"
!define MUI_UNICON "..\SFW\Assets\icon.ico"

!if /FileExists "..\signing.local.json"
  !define SIGN_COMMAND 'powershell.exe -NoProfile -NonInteractive -ExecutionPolicy RemoteSigned -File "..\Sign.ps1"'
  !system '${SIGN_COMMAND} "${SOURCE}\${APP_EXE}" "${SOURCE}\${SERVICE_EXE}" "${SOURCE}\Libbox.dll" \
    "${SOURCE}\libcronet.dll" "${SOURCE}\ghostty-windows.dll" "${SOURCE}\e_sqlite3.dll" "..\build\installer\InstallerSupport.exe"' = 0
  !uninstfinalize '${SIGN_COMMAND} "%1"' = 0
  !finalize '${SIGN_COMMAND} "%1"' = 0
!endif

Name "sing-box-xuzhimo"
BrandingText " "
OutFile "..\build\SFW-${VERSION}-${ARCH}.exe"
VIProductVersion "${FILE_VERSION}"
VIAddVersionKey /LANG=1033 "ProductName" "sing-box-xuzhimo"
VIAddVersionKey /LANG=1033 "ProductVersion" "${VERSION}"
VIAddVersionKey /LANG=1033 "FileVersion" "${VERSION}"
VIAddVersionKey /LANG=1033 "FileDescription" "sing-box for Windows (xuzhimo) Setup"
VIAddVersionKey /LANG=1033 "CompanyName" "xuzhimo"
VIAddVersionKey /LANG=1033 "LegalCopyright" "Copyright © nekohasekai"

!define APP_FILENAME "sing-box-xuzhimo"
!if "${ARCH}" == "x64"
  !define APP_64
!else if "${ARCH}" == "arm64"
  !define APP_ARM64
!else
  !error "Unsupported architecture"
!endif

!include FileFunc.nsh
!include nsDialogs.nsh
!include WinMessages.nsh
!include StrFunc.nsh
${StrStr}
!include InstallOptions.nsh
!include Service.nsh

Var Staging
Var Previous
Var Switched
Var HasPrevious

ShowInstDetails show
ShowUninstDetails show
!define MUI_HEADERIMAGE
!define MUI_HEADERIMAGE_BITMAP "installerHeader.bmp"
!define MUI_WELCOMEFINISHPAGE_BITMAP "installerSidebar.bmp"
!define MUI_ABORTWARNING
!insertmacro customWelcomePage
!define MUI_PAGE_CUSTOMFUNCTION_PRE skipAcceptedLicensePage
!insertmacro MUI_PAGE_LICENSE "..\LICENSE"
!insertmacro customPageAfterChangeDir
!insertmacro MUI_PAGE_INSTFILES
Var finishRunCheckbox
!define MUI_FINISHPAGE_SHOWREADME
!define MUI_FINISHPAGE_SHOWREADME_TEXT "$(createDesktopShortcut)"
!define MUI_FINISHPAGE_SHOWREADME_FUNCTION CreateDesktopShortcut
!define MUI_PAGE_CUSTOMFUNCTION_SHOW ShowFinishOptions
!define MUI_PAGE_CUSTOMFUNCTION_LEAVE LeaveFinishOptions
!insertmacro MUI_PAGE_FINISH
!insertmacro customUnWelcomePage
!insertmacro MUI_UNPAGE_INSTFILES
!insertmacro MUI_UNPAGE_FINISH
!insertmacro MUI_LANGUAGE "English"
!insertmacro MUI_LANGUAGE "SimpChinese"
!insertmacro MUI_LANGUAGE "TradChinese"
!insertmacro MUI_LANGUAGE "Russian"
!insertmacro MUI_LANGUAGE "Farsi"
!include /CHARSET=UTF8 Strings.nsh

!macro Initialize
  SetRegView 64
  SetShellVarContext all
  System::Call 'kernel32::CreateMutexW(p 0, i 0, w "Global\xuzhimo.SFW.Setup") p .r0 ?e'
  Pop $1
  ${If} $1 == 183
    MessageBox MB_ICONSTOP "Another sing-box-xuzhimo setup is running." /SD IDOK
    Abort
  ${EndIf}
  InitPluginsDir
  File /oname=$PLUGINSDIR\InstallerSupport.exe "..\build\installer\InstallerSupport.exe"
!macroend

Function ReadInstallLocation
  ReadRegStr $previousInstallDir HKLM "Software\${PRODUCT_ID}" "InstallLocation"
FunctionEnd

Function .onInit
  ${IfNot} ${AtLeastWin10}
  ${OrIfNot} ${AtLeastBuild} 19041
    MessageBox MB_ICONSTOP "Windows 10 version 2004 or later is required." /SD IDOK
    Abort
  ${EndIf}
  !insertmacro Initialize
  Call SFWResolveServiceUser
  Call ReadInstallLocation
  ${If} $previousInstallDir == ""
    SetRegView 32
    Call ReadInstallLocation
    SetRegView 64
  ${EndIf}
  ${IfNot} ${FileExists} "$previousInstallDir\${UNINSTALL_EXE}"
    StrCpy $previousInstallDir ""
  ${ElseIfNot} ${FileExists} "$previousInstallDir\${LEGACY_APP_EXE}"
  ${AndIfNot} ${FileExists} "$previousInstallDir\${APP_EXE}"
    StrCpy $previousInstallDir ""
  ${EndIf}
  ${If} $INSTDIR == ""
    StrCpy $INSTDIR "$previousInstallDir"
    ${If} $INSTDIR == ""
      StrCpy $INSTDIR "$PROGRAMFILES64\sing-box-xuzhimo"
    ${EndIf}
  ${EndIf}
  ${GetParameters} $R0
  ClearErrors
  ${GetOptions} $R0 "--updated" $R1
  ${IfNot} ${Errors}
    StrCpy $isUpdated 1
  ${EndIf}
  ClearErrors
  ${GetOptions} $R0 "--force-run" $R1
  ${IfNot} ${Errors}
    StrCpy $forceRun 1
  ${EndIf}
  !insertmacro customInit
FunctionEnd

Function un.onInit
  !insertmacro Initialize
  ReadRegStr $ServiceUserSid HKLM "${INSTALLATION_LAYOUT_REGISTRY_KEY}" "ServiceUserSid"
  !insertmacro customUnInit
FunctionEnd

Function Launch
  Exec '"$WINDIR\explorer.exe" "$INSTDIR\${APP_EXE}"'
FunctionEnd

!macro CreateApplicationShortcut path
  CreateShortcut "${path}" "$INSTDIR\${APP_EXE}"
  Push $0
  nsExec::Exec '"$PLUGINSDIR\InstallerSupport.exe" shortcut "${path}" "${APP_ID}"'
  Pop $0
  Pop $0
!macroend

Function CreateDesktopShortcut
  !insertmacro CreateApplicationShortcut "$DESKTOP\${PRODUCT}.lnk"
  System::Call 'shell32::SHChangeNotify(i 0x08000000, i 0, p 0, p 0)'
FunctionEnd

Function ShowFinishOptions
  ${If} $isUpdated == 1
  ${AndIf} $forceRun == 1
    Call Launch
    Quit
  ${EndIf}
  StrCpy $0 0
  ${If} ${FileExists} "$DESKTOP\${PRODUCT}.lnk"
    StrCpy $0 1
  ${EndIf}
  SetShellVarContext current
  ${If} ${FileExists} "$DESKTOP\${PRODUCT}.lnk"
    StrCpy $0 1
  ${EndIf}
  SetShellVarContext all
  ${If} $0 == 1
    ${NSD_SetState} $mui.FinishPage.ShowReadme ${BST_UNCHECKED}
    ShowWindow $mui.FinishPage.ShowReadme ${SW_HIDE}
    StrCpy $0 90
  ${Else}
    StrCpy $0 100
  ${EndIf}
  ${IfNot} ${RebootFlag}
    ${NSD_CreateCheckBox} 120u $0u 195u 10u "$(MUI_TEXT_FINISH_RUN)"
    Pop $finishRunCheckbox
    SetCtlColors $finishRunCheckbox "${MUI_TEXTCOLOR}" "${MUI_BGCOLOR}"
    ${NSD_SetState} $finishRunCheckbox ${BST_CHECKED}
  ${EndIf}
FunctionEnd

Function LeaveFinishOptions
  ${IfNot} ${RebootFlag}
    ${NSD_GetState} $finishRunCheckbox $0
    ${If} $0 == ${BST_CHECKED}
      Call Launch
    ${EndIf}
  ${EndIf}
FunctionEnd

!macro CloseApplication directory
  DetailPrint "$(checkingRunningApplication)"
  ${Do}
    ClearErrors
    ExecWait '"$PLUGINSDIR\InstallerSupport.exe" close "${directory}"' $0
    IfErrors 0 +2
      StrCpy $0 1
    ${If} $0 == 0
      StrCpy $ServiceError ""
      ${Break}
    ${EndIf}
    MessageBox MB_RETRYCANCEL|MB_ICONEXCLAMATION "Could not close sing-box-xuzhimo (error $0)." /SD IDCANCEL IDRETRY retryClose
    ${If} $Staging != ""
      RMDir /r "$Staging"
    ${EndIf}
    SetErrorLevel 2
    Quit
    retryClose:
  ${Loop}
!macroend

!define RUN_KEY "Software\Microsoft\Windows\CurrentVersion\Run"
!define RUN_VALUE "SFW-xuzhimo"
!define STARTUP_APPROVED_KEY "Software\Microsoft\Windows\CurrentVersion\Explorer\StartupApproved\Run"
!macro MigrateLogin name
  ReadRegStr $0 HKU "$ServiceUserSid\${RUN_KEY}" "${name}"
  ${If} $0 == '"$previousInstallDir\${LEGACY_APP_EXE}" --start-at-login'
  ${OrIf} $0 == '"$previousInstallDir\${LEGACY_APP_EXE}"'
  ${OrIf} $0 == '"$previousInstallDir\${APP_EXE}" --start-at-login'
  ${OrIf} $0 == '"$previousInstallDir\${APP_EXE}"'
    DeleteRegValue HKU "$ServiceUserSid\${RUN_KEY}" "${name}"
    WriteRegStr HKU "$ServiceUserSid\${RUN_KEY}" "${RUN_VALUE}" '"$INSTDIR\${APP_EXE}" --start-at-login'
    !if "${name}" != "${RUN_VALUE}"
      System::Call 'advapi32::RegGetValueW(p 0x80000003, w "$ServiceUserSid\${STARTUP_APPROVED_KEY}", w "${name}", i 0x8, p 0, @r1, *i 64) i.r2'
      ${If} $2 == 0
        System::Call '*$1(&i1.r3)'
        IntOp $3 $3 & 1
        DeleteRegValue HKU "$ServiceUserSid\${STARTUP_APPROVED_KEY}" "${name}"
        ${If} $3 == 1
          WriteRegBin HKU "$ServiceUserSid\${STARTUP_APPROVED_KEY}" "${RUN_VALUE}" 030000000000000000000000
        ${Else}
          DeleteRegValue HKU "$ServiceUserSid\${STARTUP_APPROVED_KEY}" "${RUN_VALUE}"
        ${EndIf}
      ${EndIf}
    !endif
  ${EndIf}
!macroend

!macro RemovePreviousRegistration id
  ReadRegStr $0 HKLM "Software\${id}" "InstallLocation"
  ${If} $0 == "$previousInstallDir"
    DeleteRegKey HKLM "${UNINSTALL_ROOT}\${id}"
    DeleteRegKey HKLM "Software\${id}"
  ${EndIf}
!macroend

!macro RegisterApplication
  WriteRegStr HKLM "Software\Classes\AppUserModelId\${APP_ID}" "DisplayName" "${PRODUCT}"
  WriteRegStr HKLM "Software\Classes\AppUserModelId\${APP_ID}" "IconUri" "$INSTDIR\Assets\icon.ico"
  WriteRegStr HKLM "Software\${PRODUCT_ID}" "InstallLocation" "$INSTDIR"
  WriteRegStr HKLM "Software\${PRODUCT_ID}" "ShortcutName" "${PRODUCT}"
  WriteRegStr HKLM "${UNINSTALL_KEY}" "DisplayName" "sing-box for Windows (xuzhimo)"
  WriteRegStr HKLM "${UNINSTALL_KEY}" "DisplayVersion" "${VERSION}"
  WriteRegStr HKLM "${UNINSTALL_KEY}" "Publisher" "xuzhimo"
  WriteRegStr HKLM "${UNINSTALL_KEY}" "InstallLocation" "$INSTDIR"
  WriteRegStr HKLM "${UNINSTALL_KEY}" "DisplayIcon" '"$INSTDIR\${APP_EXE}",0'
  WriteRegStr HKLM "${UNINSTALL_KEY}" "UninstallString" '"$INSTDIR\${UNINSTALL_EXE}"'
  WriteRegStr HKLM "${UNINSTALL_KEY}" "QuietUninstallString" '"$INSTDIR\${UNINSTALL_EXE}" /S'
  WriteRegDWORD HKLM "${UNINSTALL_KEY}" "EstimatedSize" ${SIZE_KB}
  WriteRegDWORD HKLM "${UNINSTALL_KEY}" "NoModify" 1
  WriteRegDWORD HKLM "${UNINSTALL_KEY}" "NoRepair" 1
  ${If} $hasExistingInstallation == 1
    SetRegView 32
    !insertmacro RemovePreviousRegistration "${PRODUCT_ID}"
    SetRegView 64
  ${EndIf}

  WriteRegStr HKLM "${PROFILE}" "" "sing-box-xuzhimo profile"
  WriteRegStr HKLM "${PROFILE}\DefaultIcon" "" '"$INSTDIR\${APP_EXE}",0'
  WriteRegStr HKLM "${PROFILE}\shell\open\command" "" '${COMMAND}'
  WriteRegStr HKLM "Software\Classes\.bpf\OpenWithProgids" "${PROFILE_PROGID}" ""
  ${If} $previousInstallDir != ""
    StrCpy $2 0
    ReadRegStr $0 HKLM "${LEGACY_PROFILE}\shell\open\command" ""
    ${If} $0 == '${OLD_COMMAND}'
    ${OrIf} $0 == '${OLD_PROFILE_COMMAND}'
      StrCpy $2 1
      DeleteRegValue HKLM "Software\Classes\.bpf\OpenWithProgids" "${LEGACY_PROFILE_PROGID}"
      ReadRegStr $1 HKLM "Software\Classes\.bpf" ""
      ${If} $1 == "${LEGACY_PROFILE_PROGID}"
        WriteRegStr HKLM "Software\Classes\.bpf" "" "${PROFILE_PROGID}"
      ${EndIf}
      DeleteRegKey HKLM "${LEGACY_PROFILE}"
    ${EndIf}
    ${If} $ServiceUserSid != ""
      StrCpy $3 0
      ReadRegStr $0 HKU "$ServiceUserSid\${LEGACY_PROFILE}\shell\open\command" ""
      ${If} $0 == '${OLD_COMMAND}'
      ${OrIf} $0 == '${OLD_PROFILE_COMMAND}'
        StrCpy $3 1
        DeleteRegKey HKU "$ServiceUserSid\${LEGACY_PROFILE}"
      ${EndIf}
      StrCpy $4 0
      ${If} $3 == 1
        StrCpy $4 1
      ${ElseIf} $2 == 1
        System::Call 'advapi32::RegOpenKeyExW(p 0x80000003, w "$ServiceUserSid\${LEGACY_PROFILE}", i 0, i 0x20019, *p .r5) i.r6'
        ${If} $6 == 0
          System::Call 'advapi32::RegCloseKey(p r5)'
        ${ElseIf} $6 == 2
          StrCpy $4 1
        ${EndIf}
      ${EndIf}
      ${If} $4 == 1
        DeleteRegValue HKU "$ServiceUserSid\Software\Classes\.bpf\OpenWithProgids" "${LEGACY_PROFILE_PROGID}"
        DeleteRegKey /ifempty HKU "$ServiceUserSid\Software\Classes\.bpf\OpenWithProgids"
        ReadRegStr $1 HKU "$ServiceUserSid\Software\Classes\.bpf" ""
        ${If} $1 == "${LEGACY_PROFILE_PROGID}"
          DeleteRegValue HKU "$ServiceUserSid\Software\Classes\.bpf" ""
        ${EndIf}
        DeleteRegKey /ifempty HKU "$ServiceUserSid\Software\Classes\.bpf"
      ${EndIf}
    ${EndIf}
  ${EndIf}
  WriteRegStr HKLM "${PROTOCOL}" "" "URL:sing-box-xuzhimo"
  WriteRegStr HKLM "${PROTOCOL}" "URL Protocol" ""
  WriteRegStr HKLM "${PROTOCOL}\DefaultIcon" "" '"$INSTDIR\${APP_EXE}",0'
  WriteRegStr HKLM "${PROTOCOL}\shell\open\command" "" '${COMMAND}'
  ${If} $ServiceUserSid != ""
  ${AndIf} $previousInstallDir != ""
    ReadRegStr $0 HKU "$ServiceUserSid\${PROTOCOL}\shell\open\command" ""
    ${If} $0 == '"$previousInstallDir\${APP_EXE}" "%1"'
      WriteRegStr HKU "$ServiceUserSid\${PROTOCOL}\shell\open\command" "" '${COMMAND}'
      WriteRegStr HKU "$ServiceUserSid\${PROTOCOL}\DefaultIcon" "" '"$INSTDIR\${APP_EXE}",0'
    ${EndIf}
    ReadRegStr $0 HKU "$ServiceUserSid\${LEGACY_PROTOCOL}\shell\open\command" ""
    ${If} $0 == '${OLD_COMMAND}'
      DeleteRegKey HKU "$ServiceUserSid\${LEGACY_PROTOCOL}"
    ${EndIf}
  ${EndIf}
  WriteRegStr HKLM "${TAILDROP_VERB_REGISTRY_KEY}" "" "$(taildropVerb)"
  WriteRegStr HKLM "${TAILDROP_VERB_REGISTRY_KEY}" "Icon" '"$INSTDIR\${APP_EXE}",0'
  WriteRegStr HKLM "${TAILDROP_VERB_REGISTRY_KEY}" "MultiSelectModel" "Player"
  WriteRegStr HKLM "${TAILDROP_VERB_REGISTRY_KEY}\command" "" '"$INSTDIR\${APP_EXE}" --taildrop-send="%1"'
  ${If} $ServiceUserSid != ""
    !insertmacro MigrateLogin "electron.app.sing-box-xuzhimo"
    !insertmacro MigrateLogin "io.xuzhimo.sfw"
    !insertmacro MigrateLogin "sing-box-xuzhimo"
    !insertmacro MigrateLogin "SFW-xuzhimo"
  ${EndIf}

  SetOutPath "$INSTDIR"
  !insertmacro CreateApplicationShortcut "$SMPROGRAMS\${PRODUCT}.lnk"
  ${If} ${FileExists} "$DESKTOP\${PRODUCT}.lnk"
    Call CreateDesktopShortcut
  ${EndIf}
  SetShellVarContext current
  ${If} ${FileExists} "$SMPROGRAMS\${PRODUCT}.lnk"
    !insertmacro CreateApplicationShortcut "$SMPROGRAMS\${PRODUCT}.lnk"
  ${EndIf}
  ${If} ${FileExists} "$DESKTOP\${PRODUCT}.lnk"
    Call CreateDesktopShortcut
  ${EndIf}
  SetShellVarContext all
  System::Call 'shell32::SHChangeNotify(i 0x08000000, i 0, p 0, p 0)'
!macroend

Section "sing-box-xuzhimo"
  !insertmacro customInstallBeforeInstallationChanges
  DetailPrint "$(copyingApplicationFiles)"
  ClearErrors
  ${If} $INSTDIR != $previousInstallDir
  ${AndIf} ${FileExists} "$INSTDIR\*.*"
    SetOutPath "$INSTDIR"
  ${Else}
    ${GetParent} "$INSTDIR" $1
    CreateDirectory "$1"
    IfErrors stageFailed
    GetTempFileName $Staging "$1"
    IfErrors stageFailed
    Delete "$Staging"
    SetOutPath "$Staging"
  ${EndIf}
  IfErrors stageFailed
  File /r "${SOURCE}\*"
  WriteUninstaller "$OUTDIR\${UNINSTALL_EXE}"
  IfErrors stageFailed
  SetOutPath "$PLUGINSDIR"
  ${If} $hasExistingInstallation == 1
    ${GetParent} "$previousInstallDir" $1
    ClearErrors
    GetTempFileName $Previous "$1"
    IfErrors stageFailed
    Delete "$Previous"
    IfErrors stageFailed
    !insertmacro CloseApplication "$previousInstallDir"
  ${EndIf}
  DetailPrint "$(stoppingService)"
  !insertmacro SFWPrepareService rollback
  !insertmacro PrepareData
  ${If} $hasExistingInstallation == 1
    DetailPrint "$(removingPreviousVersion)"
    ClearErrors
    Rename "$previousInstallDir" "$Previous"
    IfErrors swapFailed
    StrCpy $HasPrevious 1
  ${EndIf}
  ${If} $Staging != ""
    ClearErrors
    Rename "$Staging" "$INSTDIR"
    IfErrors swapFailed
    StrCpy $Switched 1
  ${EndIf}
  !insertmacro SFWInstallService rollback
  !insertmacro CommitData
  !insertmacro RegisterApplication
  ${If} $HasPrevious == 1
    RMDir /r "$Previous"
    ${If} ${FileExists} "$Previous\*.*"
      Rename "$Previous" "$previousInstallDir.previous"
    ${EndIf}
  ${EndIf}
  ${If} ${Silent}
  ${AndIf} $forceRun == 1
    Call Launch
  ${EndIf}
  Goto done

  swapFailed:
    StrCpy $ServiceError "Could not replace the application files in $INSTDIR."
  rollback:
    SetOutPath "$PLUGINSDIR"
    ${If} $Switched == 1
      ClearErrors
      Rename "$INSTDIR" "$Staging"
      IfErrors restoreFailed
    ${EndIf}
    ${If} $HasPrevious == 1
      ClearErrors
      Rename "$Previous" "$previousInstallDir"
      IfErrors restoreFailed
    ${EndIf}
    Goto restoreData
  restoreFailed:
    StrCpy $ServiceError "$ServiceError$\r$\nCould not restore the previous application from $Previous."
  restoreData:
    ${If} $dataMigrationPrepared == 1
      !insertmacro executeDataTransition "Rollback"
      ${If} $1 != 0
        StrCpy $ServiceError "$ServiceError$\r$\n$(dataMigrationCleanupFailed)"
      ${EndIf}
    ${EndIf}
    !insertmacro SFWRollbackService
    Goto failed
  stageFailed:
    StrCpy $ServiceError "Could not prepare the application files for $INSTDIR."
  failed:
    SetOutPath "$PLUGINSDIR"
    ${If} $Staging != ""
      RMDir /r "$Staging"
    ${EndIf}
    MessageBox MB_ICONSTOP "$ServiceError" /SD IDOK
    SetErrorLevel 1
    Abort
  done:
SectionEnd

Section "Uninstall"
  !insertmacro CloseApplication "$INSTDIR"
  !insertmacro SFWUninstallService unFail
  !insertmacro RemoveData
  DeleteRegKey HKLM "Software\Classes\AppUserModelId\${APP_ID}"
  ReadRegStr $0 HKLM "${TAILDROP_VERB_REGISTRY_KEY}\command" ""
  ${If} $0 == '"$INSTDIR\${APP_EXE}" --taildrop-send="%1"'
    DeleteRegKey HKLM "${TAILDROP_VERB_REGISTRY_KEY}"
  ${EndIf}
  ${If} $ServiceUserSid != ""
    ReadRegStr $0 HKU "$ServiceUserSid\${RUN_KEY}" "${RUN_VALUE}"
    ${If} $0 == '"$INSTDIR\${APP_EXE}"'
    ${OrIf} $0 == '"$INSTDIR\${APP_EXE}" --start-at-login'
      DeleteRegValue HKU "$ServiceUserSid\${RUN_KEY}" "${RUN_VALUE}"
      DeleteRegValue HKU "$ServiceUserSid\${STARTUP_APPROVED_KEY}" "${RUN_VALUE}"
    ${EndIf}
  ${EndIf}
  DeleteRegKey HKLM "${UNINSTALL_KEY}"
  DeleteRegKey HKLM "Software\${PRODUCT_ID}"
  ReadRegStr $0 HKLM "${PROFILE}\shell\open\command" ""
  ${If} $0 == '${COMMAND}'
    DeleteRegValue HKLM "Software\Classes\.bpf\OpenWithProgids" "${PROFILE_PROGID}"
    DeleteRegKey /ifempty HKLM "Software\Classes\.bpf\OpenWithProgids"
    ReadRegStr $1 HKLM "Software\Classes\.bpf" ""
    ${If} $1 == "${PROFILE_PROGID}"
      DeleteRegValue HKLM "Software\Classes\.bpf" ""
    ${EndIf}
    DeleteRegKey /ifempty HKLM "Software\Classes\.bpf"
    DeleteRegKey HKLM "${PROFILE}"
  ${EndIf}
  ReadRegStr $0 HKLM "${PROTOCOL}\shell\open\command" ""
  ${If} $0 == '${COMMAND}'
    DeleteRegKey HKLM "${PROTOCOL}"
  ${EndIf}
  ${If} $ServiceUserSid != ""
    ReadRegStr $0 HKU "$ServiceUserSid\${PROTOCOL}\shell\open\command" ""
    ${If} $0 == '${COMMAND}'
      DeleteRegKey HKU "$ServiceUserSid\${PROTOCOL}"
    ${EndIf}
  ${EndIf}
  Delete "$SMPROGRAMS\${PRODUCT}.lnk"
  Delete "$DESKTOP\${PRODUCT}.lnk"
  SetShellVarContext current
  Delete "$SMPROGRAMS\${PRODUCT}.lnk"
  Delete "$DESKTOP\${PRODUCT}.lnk"
  SetShellVarContext all
  SetOutPath "$PROGRAMFILES64"
  RMDir /r "$INSTDIR"
  System::Call 'shell32::SHChangeNotify(i 0x08000000, i 0, p 0, p 0)'
  Goto done
  unFail:
    MessageBox MB_ICONSTOP "$ServiceError" /SD IDOK
    SetErrorLevel 1
    Abort
  done:
SectionEnd
