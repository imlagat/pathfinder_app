@echo off
setlocal
cd /d "%~dp0"

where python >nul 2>nul
if errorlevel 1 (
  echo Python 3 is required. Install it from python.org and run this again.
  pause
  exit /b 1
)

echo Installing PyInstaller...
python -m pip install --upgrade pyinstaller
if errorlevel 1 (
  echo Could not install PyInstaller.
  pause
  exit /b 1
)

echo Building PathFinder.exe...
python -m PyInstaller --noconfirm --onefile --clean --name PathFinder --add-data "server.py;." --add-data "public;public" launcher.py
if errorlevel 1 (
  echo Build failed.
  pause
  exit /b 1
)

echo.
echo Done: %cd%\dist\PathFinder.exe
pause
