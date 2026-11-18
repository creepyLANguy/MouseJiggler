@echo off
setlocal EnableExtensions
title Download and Build Mouse Jiggler

set "ARCHIVE_URL=https://codeload.github.com/creepyLANguy/MouseJiggler/zip/refs/heads/main"
set "WORK_DIR=%TEMP%\MouseJiggler-Latest"
set "ZIP_FILE=%TEMP%\MouseJiggler-main.zip"
set "SOURCE_DIR=%WORK_DIR%\MouseJiggler-main"
set "SCRIPT_DIR=%~dp0"

rem Pass paths through environment variables to avoid quoting issues in PowerShell.
set "MJ_WORK=%WORK_DIR%"
set "MJ_ZIP=%ZIP_FILE%"

echo ========================================
echo   MOUSE JIGGLER - LATEST VERSION BUILDER
echo ========================================
echo.

rem Start from a clean temporary folder so this always builds the latest source.
if exist "%WORK_DIR%" (
    rmdir /s /q "%WORK_DIR%"
    if exist "%WORK_DIR%" goto cleanup_failed
)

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
echo The build output will be created in the temporary folder.
echo After the build finishes, this script will copy the EXE here:
echo "%SCRIPT_DIR%MouseJiggler.exe"
echo.

pushd "%SOURCE_DIR%"
if errorlevel 1 goto folder_open_failed

call Build-Windows.bat
set "BUILD_EXIT_CODE=%ERRORLEVEL%"
popd

if not "%BUILD_EXIT_CODE%"=="0" goto build_failed

rem The build script creates the EXE in the temporary source folder.
if not exist "%SOURCE_DIR%\dist\MouseJiggler.exe" goto executable_missing

rem Copy the completed executable beside this update/install script.
echo.
echo Copying MouseJiggler.exe to the folder containing this script...
copy /y "%SOURCE_DIR%\dist\MouseJiggler.exe" "%SCRIPT_DIR%MouseJiggler.exe" >nul
if errorlevel 1 goto executable_copy_failed
if not exist "%SCRIPT_DIR%MouseJiggler.exe" goto executable_copy_failed

echo.
echo ========================================
echo   MOUSE JIGGLER - INSTALLATION COMPLETE
echo ========================================
echo.
echo MouseJiggler.exe was copied successfully to:
echo "%SCRIPT_DIR%MouseJiggler.exe"
echo.
echo The temporary build copy is located at:
echo "%SOURCE_DIR%\dist\MouseJiggler.exe"
echo.
pause
exit /b 0

:cleanup_failed
echo ERROR: Could not remove the previous temporary download folder:
echo %WORK_DIR%
echo Close any programs using that folder and try again.
echo.
pause
exit /b 1

:archive_cleanup_failed
echo ERROR: Could not remove the previous downloaded ZIP file:
echo %ZIP_FILE%
echo Close any programs using that file and try again.
echo.
pause
exit /b 1

:folder_create_failed
echo ERROR: Could not create the temporary download folder:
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

:executable_copy_failed
echo.
echo ERROR: MouseJiggler.exe was built but could not be copied beside this script.
echo Source: %SOURCE_DIR%\dist\MouseJiggler.exe
echo Destination: %SCRIPT_DIR%MouseJiggler.exe
echo Check that the destination folder is writable and the file is not locked.
echo.
pause
exit /b 1
