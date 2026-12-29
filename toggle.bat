@echo off
setlocal
if not exist "%~dp0scripts\toggle.ps1" (
  echo Extract the whole ZIP first: right-click the ZIP, "Extract All", then open toggle.bat in the extracted folder.
  echo Extrais d'abord tout le ZIP : clic droit, "Extraire tout", puis lance toggle.bat dans le dossier extrait.
  echo.
  pause
  exit /b 1
)
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0scripts\toggle.ps1" %*
echo.
pause