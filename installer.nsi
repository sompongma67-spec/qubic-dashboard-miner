Unicode true
Name "Qubic Miner"
OutFile "QubicMiner-Setup.exe"
RequestExecutionLevel user
InstallDir "$LOCALAPPDATA\QubicMiner"
Icon "qubic.ico"
UninstallIcon "qubic.ico"
ShowInstDetails nevershow
AutoCloseWindow true
Page instfiles
UninstPage uninstConfirm
UninstPage instfiles

Section
  SetOutPath "$INSTDIR"
  File dashboard.html
  File server.ps1
  File start-hidden.vbs
  File qubic.ico
  WriteUninstaller "$INSTDIR\Uninstall.exe"
  CreateShortcut "$DESKTOP\Qubic Miner.lnk" "$SYSDIR\wscript.exe" '"$INSTDIR\start-hidden.vbs"' "$INSTDIR\qubic.ico"
  CreateDirectory "$SMPROGRAMS\Qubic Miner"
  CreateShortcut "$SMPROGRAMS\Qubic Miner\Qubic Miner.lnk" "$SYSDIR\wscript.exe" '"$INSTDIR\start-hidden.vbs"' "$INSTDIR\qubic.ico"
  CreateShortcut "$SMPROGRAMS\Qubic Miner\Uninstall.lnk" "$INSTDIR\Uninstall.exe"
  IfFileExists "$INSTDIR\qli-Client.exe" +3
  MessageBox MB_OK "ติดตั้งแล้ว ขั้นต่อไป: โหลด qli-Client.exe จาก qubic.li แล้วกด + เพิ่มไฟล์ ในแดชบอร์ด$\r$\n$\r$\nInstalled. Next: download qli-Client.exe from qubic.li and add it with the + button."
  ExecShell "open" "https://github.com/qubic-li/client"
  Exec '"$SYSDIR\wscript.exe" "$INSTDIR\start-hidden.vbs"'
SectionEnd

Section "Uninstall"
  Delete "$INSTDIR\dashboard.html"
  Delete "$INSTDIR\server.ps1"
  Delete "$INSTDIR\start-hidden.vbs"
  Delete "$INSTDIR\qubic.ico"
  Delete "$INSTDIR\Uninstall.exe"
  Delete "$DESKTOP\Qubic Miner.lnk"
  Delete "$SMPROGRAMS\Qubic Miner\*.lnk"
  RMDir "$SMPROGRAMS\Qubic Miner"
  RMDir "$INSTDIR"
SectionEnd
