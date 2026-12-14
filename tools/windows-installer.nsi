Unicode true
!include "MUI2.nsh"
Name "PoB CN"
OutFile "${OUTPUT}"
InstallDir "$LOCALAPPDATA\PoB_CN"
RequestExecutionLevel user
SetCompressor /SOLID lzma

!insertmacro MUI_PAGE_DIRECTORY
!insertmacro MUI_PAGE_INSTFILES
!insertmacro MUI_UNPAGE_CONFIRM
!insertmacro MUI_UNPAGE_INSTFILES
!insertmacro MUI_LANGUAGE "SimpChinese"

Section
  SetOutPath "$INSTDIR"
  File /r "${PAYLOAD}\*"
  WriteUninstaller "$INSTDIR\Uninstall.exe"
  IfSilent done
  SetOutPath "$INSTDIR\runtime"
  CreateShortCut "$SMPROGRAMS\PoB CN.lnk" "$INSTDIR\runtime\Path of Building.exe"
  WriteRegStr HKCU "Software\Microsoft\Windows\CurrentVersion\Uninstall\PoB_CN" "DisplayName" "PoB CN"
  WriteRegStr HKCU "Software\Microsoft\Windows\CurrentVersion\Uninstall\PoB_CN" "UninstallString" '"$INSTDIR\Uninstall.exe"'
  done:
SectionEnd

Section "Uninstall"
  !include "${REMOVE_FILES}"
  Delete "$SMPROGRAMS\PoB CN.lnk"
  DeleteRegKey HKCU "Software\Microsoft\Windows\CurrentVersion\Uninstall\PoB_CN"
  Delete "$INSTDIR\Uninstall.exe"
  RMDir "$INSTDIR"
SectionEnd
