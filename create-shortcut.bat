@echo off
cd /d "%~dp0"
powershell -NoProfile -Command "$d=(Get-Location).Path; $s=(New-Object -ComObject WScript.Shell).CreateShortcut([Environment]::GetFolderPath('Desktop')+'\Qubic Miner.lnk'); $s.TargetPath='wscript.exe'; $s.Arguments=[char]34+$d+'\start-hidden.vbs'+[char]34; $s.WorkingDirectory=$d; $s.IconLocation=$d+'\qubic.ico'; $s.Save()"
echo Done. See the Qubic Miner icon on your desktop.
pause
