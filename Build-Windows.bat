@echo off
setlocal EnableExtensions
cd /d "%~dp0"
title Build Mouse Jiggler

set "PYTHON_EXE="
set "PYTHON_ARGS="
set "LOCAL_PYTHON=%LOCALAPPDATA%\Programs\Python\Python314\python.exe"
set "PYTHON_INSTALLER=%TEMP%\MouseJiggler-Python-3.14.10-amd64.exe"
set "PYTHON_INSTALLER_URL=https://www.python.org/ftp/python/3.14.10/python-3.14.10-amd64.exe"
set "PYTHON_INSTALLER_SHA256=92480239264744fe0386a1bd8275786fefa126e3129e56a68e22b52c73329965"

echo ========================================
echo       MOUSE JIGGLER - EXE BUILDER
echo ========================================
echo.

rem Reuse a per-user Python 3.14 install if present.
if exist "%LOCAL_PYTHON%" goto use_local_python

rem Otherwise, check whether the Python launcher can find Python 3.14.
py -3.14 --version >nul 2>&1
if not errorlevel 1 goto use_python_launcher

rem Download Python automatically; do not open a browser or require winget.
echo Python 3.14 was not found on this build computer.
echo Downloading the official Python 3.14.10 installer...
echo This is a per-user install and does not require administrator permissions.
echo.

if /i not "%PROCESSOR_ARCHITECTURE%"=="AMD64" goto unsupported_arch

powershell.exe -NoLogo -NoProfile -NonInteractive -ExecutionPolicy Bypass -Command "$ErrorActionPreference='Stop'; $ProgressPreference='SilentlyContinue'; [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12; Invoke-WebRequest -Uri '%PYTHON_INSTALLER_URL%' -OutFile '%PYTHON_INSTALLER%'; $actual = (Get-FileHash -LiteralPath '%PYTHON_INSTALLER%' -Algorithm SHA256).Hash; if ($actual -ne '%PYTHON_INSTALLER_SHA256%') { throw 'The downloaded Python installer failed SHA-256 verification.' }"
if errorlevel 1 goto python_download_failed

echo.
echo Installing Python for the current Windows user...
echo.
"%PYTHON_INSTALLER%" /quiet InstallAllUsers=0 TargetDir="%LOCALAPPDATA%\Programs\Python\Python314" Include_launcher=0 Include_pip=1 Include_test=0 PrependPath=0 Shortcuts=0
if errorlevel 1 goto python_install_failed

if exist "%LOCAL_PYTHON%" goto use_local_python
py -3.14 --version >nul 2>&1
if not errorlevel 1 goto use_python_launcher

echo.
echo Python installation completed, but the expected interpreter was not found.
echo Check the Python installation log or rerun this builder.
goto failed

:unsupported_arch
echo ERROR: This automatic build setup currently supports 64-bit Intel/AMD Windows.
echo Your detected architecture is %PROCESSOR_ARCHITECTURE%.
echo No browser will be opened and no administrator access will be requested.
goto failed

:python_download_failed
echo.
echo ERROR: Python could not be downloaded or failed checksum verification.
echo Check your internet connection, then run this builder again.
goto failed

:python_install_failed
echo.
echo ERROR: The per-user Python installation did not complete successfully.
echo No administrator access was requested.
goto failed

:use_local_python
set "PYTHON_EXE=%LOCAL_PYTHON%"
set "PYTHON_ARGS="
goto python_ready

:use_python_launcher
set "PYTHON_EXE=py"
set "PYTHON_ARGS=-3.14"
goto python_ready

:python_ready
echo.
echo Using the following Python installation:
"%PYTHON_EXE%" %PYTHON_ARGS% --version
if errorlevel 1 goto failed

echo.
echo Creating a fresh isolated build environment...
if exist ".build-venv" rmdir /s /q ".build-venv"
if exist ".build-venv" goto failed
"%PYTHON_EXE%" %PYTHON_ARGS% -m venv .build-venv
if errorlevel 1 goto failed

echo.
echo Installing build tools and application dependencies...
".build-venv\Scripts\python.exe" -m pip install --disable-pip-version-check --upgrade pip
if errorlevel 1 goto failed
".build-venv\Scripts\python.exe" -m pip install --disable-pip-version-check -r requirements-build.txt
if errorlevel 1 goto failed

echo.
echo Packaging MouseJiggler.exe...
".build-venv\Scripts\python.exe" -m PyInstaller --noconfirm --clean --onefile --windowed --name MouseJiggler --collect-all pystray --collect-all PIL --hidden-import=pystray._win32 mouse_jiggler.py
if errorlevel 1 goto failed

echo.
if not exist "dist\MouseJiggler.exe" goto executable_missing

rem When called by the update/install script, leave launching and pausing to
rem that script. It will copy the EXE to its own folder and launch that copy.
if /i "%MJ_WRAPPER_MODE%"=="1" goto wrapper_build_complete

echo Starting MouseJiggler.exe...
start "" "%CD%\dist\MouseJiggler.exe"
if errorlevel 1 goto executable_launch_failed

echo.
echo ========================================
echo BUILD COMPLETE
echo ========================================
echo.
echo Your standalone executable is:
echo %CD%\dist\MouseJiggler.exe
echo.
echo MouseJiggler.exe has been launched successfully.
echo Mouse Jiggler is now running and available in the system tray.
echo Copy ONLY MouseJiggler.exe to another end-user Windows PC.
echo No Python, pip, administrator rights, or internet connection is needed there.
echo.
pause
exit /b 0

:wrapper_build_complete
echo.
echo ========================================
echo BUILD COMPLETE
echo ========================================
echo.
echo Temporary build output is:
echo %CD%\dist\MouseJiggler.exe
echo.
echo Returning control to the update/install script...
echo.
exit /b 0

:executable_missing
echo.
echo ERROR: The build completed, but dist\MouseJiggler.exe was not found.
goto failed

:executable_launch_failed
echo.
echo ERROR: The executable was built but Windows could not start it.
goto failed

:failed
echo.
echo BUILD FAILED. Review the error messages above.
echo.
pause
exit /b 1
