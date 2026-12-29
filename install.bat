@echo off
setlocal
if not exist "%~dp0scripts\install.ps1" (
  echo Extract the whole ZIP first: right-click the ZIP, "Extract All", then open install.bat in the extracted folder.
  echo Extrais d'abord tout le ZIP : clic droit, "Extraire tout", puis lance install.bat dans le dossier extrait.
  echo.
  pause
  exit /b 1
)
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0scripts\install.ps1" %*
echo.
pause