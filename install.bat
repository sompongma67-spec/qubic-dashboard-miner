@echo off
set "D=%LOCALAPPDATA%\QubicMiner"
if not exist "%D%" mkdir "%D%"
for %%F in (dashboard.html server.ps1 start-hidden.vbs start-dashboard.bat create-shortcut.bat qubic.ico) do copy /y "%~dp0%%F" "%D%\" >nul || goto fail
echo Installed to %D%
call "%D%\create-shortcut.bat"
if not exist "%D%\qli-Client.exe" echo Next: get qli-Client.exe from qubic.li, then add it with the "+" button in the dashboard.
pause
exit /b
:fail
echo Install failed. Extract the whole zip first.
pause
