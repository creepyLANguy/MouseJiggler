@echo off
setlocal EnableExtensions
title Download and Build Mouse Jiggler

set "ARCHIVE_URL=https://codeload.github.com/creepyLANguy/MouseJiggler/zip/refs/heads/main"
set "RUN_ID=%RANDOM%-%RANDOM%-%RANDOM%"
set "WORK_DIR=%TEMP%\MouseJiggler-Latest-%RUN_ID%"
set "ZIP_FILE=%TEMP%\MouseJiggler-main-%RUN_ID%.zip"
set "SOURCE_DIR=%WORK_DIR%\MouseJiggler-main"
set "SCRIPT_DIR=%~dp0"

rem Pass paths through environment variables to avoid quoting issues in PowerShell.
set "MJ_WORK=%WORK_DIR%"
set "MJ_ZIP=%ZIP_FILE%"

echo ========================================
echo   MOUSE JIGGLER - LATEST VERSION BUILDER
echo ========================================
echo.

rem Use a unique temporary folder for each run. This avoids conflicts with an
rem earlier MouseJiggler.exe that may still be running from an older temp folder.
if exist "%WORK_DIR%" goto folder_create_failed

if exist "%ZIP_FILE%" (
    del /q "%ZIP_FILE%"
    if exist "%ZIP_FILE%" goto archive_cleanup_failed
)

mkdir "%WORK_DIR%"
if errorlevel 1 goto folder_create_failed

echo Downloading the latest Mouse Jiggler source from GitHub...
echo Branch: main
echo.

rem Download and extract the public main-branch ZIP using Windows PowerShell.
powershell.exe -NoLogo -NoProfile -NonInteractive -ExecutionPolicy Bypass -Command "$ErrorActionPreference='Stop'; $ProgressPreference='SilentlyContinue'; [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12; Invoke-WebRequest -Uri '%ARCHIVE_URL%' -OutFile $env:MJ_ZIP; Expand-Archive -LiteralPath $env:MJ_ZIP -DestinationPath $env:MJ_WORK -Force"
if errorlevel 1 goto download_failed

if not exist "%SOURCE_DIR%\Build-Windows.bat" goto build_script_missing

rem The extracted source is in place; the ZIP is no longer needed.
del /q "%ZIP_FILE%"

echo.
echo Source downloaded and extracted successfully.
echo Starting the build from the downloaded folder...
echo.
echo The final executable will be copied beside this script:
echo "%SCRIPT_DIR%MouseJiggler.exe"
echo.

pushd "%SOURCE_DIR%"
if errorlevel 1 goto folder_open_failed

rem Tell Build-Windows.bat that this is an installer-managed build.
rem In this mode it must not launch the temporary EXE or pause before returning.
set "MJ_WRAPPER_MODE=1"
call Build-Windows.bat
set "BUILD_EXIT_CODE=%ERRORLEVEL%"
set "MJ_WRAPPER_MODE="
popd

if not "%BUILD_EXIT_CODE%"=="0" goto build_failed

rem Confirm the build output exists before attempting the copy.
if not exist "%SOURCE_DIR%\dist\MouseJiggler.exe" goto executable_missing

rem The destination may be the currently running desktop copy. Close the app
rem before replacing it; also clears any older temp-launched instance.
echo.
echo Closing any currently running MouseJiggler.exe before updating...
taskkill /IM MouseJiggler.exe /T /F >nul 2>&1
timeout /t 2 /nobreak >nul
tasklist /FI "IMAGENAME eq MouseJiggler.exe" /NH | find /I "MouseJiggler.exe" >nul
if not errorlevel 1 goto executable_close_failed

echo Copying MouseJiggler.exe beside this update/install script...
copy /y "%SOURCE_DIR%\dist\MouseJiggler.exe" "%SCRIPT_DIR%MouseJiggler.exe" >nul
if errorlevel 1 goto executable_copy_failed
if not exist "%SCRIPT_DIR%MouseJiggler.exe" goto executable_copy_failed

rem The temporary build is no longer needed. Remove it before launching the
rem desktop copy so the running application never locks the temporary folder.
rmdir /s /q "%WORK_DIR%"
if exist "%WORK_DIR%" (
    echo.
    echo WARNING: The temporary build folder could not be removed:
    echo "%WORK_DIR%"
    echo The desktop executable was copied successfully, so this is not fatal.
)

echo.
echo Starting the desktop copy of MouseJiggler.exe...
start "" "%SCRIPT_DIR%MouseJiggler.exe"
if errorlevel 1 goto executable_launch_failed

echo.
echo ========================================
echo   MOUSE JIGGLER - INSTALLATION COMPLETE
echo ========================================
echo.
echo MouseJiggler.exe was copied to and launched from:
echo "%SCRIPT_DIR%MouseJiggler.exe"
echo.
pause
exit /b 0

:archive_cleanup_failed
echo ERROR: Could not remove the downloaded ZIP file:
echo %ZIP_FILE%
echo Close any programs using that file and try again.
echo.
pause
exit /b 1

:folder_create_failed
echo ERROR: Could not create the unique temporary download folder:
echo %WORK_DIR%
echo.
pause
exit /b 1

:download_failed
echo.
echo ERROR: The latest source could not be downloaded or extracted from GitHub.
echo Check your internet connection and try again.
echo The repository must be publicly accessible for this download method.
echo.
pause
exit /b 1

:build_script_missing
echo ERROR: Build-Windows.bat was not present in the downloaded archive.
echo The GitHub repository archive may be incomplete or the main branch may have changed.
echo.
pause
exit /b 1

:folder_open_failed
echo ERROR: Could not enter the downloaded source folder:
echo %SOURCE_DIR%
echo.
pause
exit /b 1

:build_failed
echo.
echo ERROR: Build-Windows.bat reported a failure.
echo Review the build output above and try again.
echo.
pause
exit /b 1

:executable_missing
echo.
echo ERROR: The build completed, but the expected executable was not found:
echo %SOURCE_DIR%\dist\MouseJiggler.exe
echo.
pause
exit /b 1

:executable_close_failed
echo.
echo ERROR: A MouseJiggler.exe process is still running and could not be closed.
echo Close Mouse Jiggler from the system tray, then run this script again.
echo.
pause
exit /b 1

:executable_copy_failed
echo.
echo ERROR: MouseJiggler.exe was built but could not be copied beside this script.
echo Source: %SOURCE_DIR%\dist\MouseJiggler.exe
echo Destination: %SCRIPT_DIR%MouseJiggler.exe
echo Check that the destination folder is writable and the file is not locked.
echo.
pause
exit /b 1

:executable_launch_failed
echo.
echo ERROR: MouseJiggler.exe was copied successfully but Windows could not launch it.
echo Destination: %SCRIPT_DIR%MouseJiggler.exe
echo.
pause
exit /b 1
