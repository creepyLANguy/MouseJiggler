@echo off
setlocal EnableExtensions
title Download and Build Mouse Jiggler

set "REPOSITORY_URL=https://github.com/creepyLANguy/MouseJiggler.git"
set "BRANCH=main"
set "WORK_DIR=%TEMP%\MouseJiggler-Latest"
set "SOURCE_DIR=%WORK_DIR%\MouseJiggler"

echo ========================================
echo   MOUSE JIGGLER - LATEST VERSION BUILDER
echo ========================================
echo.

rem Git uses the credentials configured on this computer to access the repository.
where git.exe >nul 2>&1
if errorlevel 1 goto git_missing

rem Start from a clean temporary folder so this always builds the latest source.
if exist "%WORK_DIR%" (
    rmdir /s /q "%WORK_DIR%"
    if exist "%WORK_DIR%" goto cleanup_failed
)

mkdir "%WORK_DIR%"
if errorlevel 1 goto folder_create_failed

echo Downloading the latest Mouse Jiggler source from GitHub...
echo Branch: %BRANCH%
echo.

git clone --depth 1 --single-branch --branch "%BRANCH%" "%REPOSITORY_URL%" "%SOURCE_DIR%"
if errorlevel 1 goto download_failed

if not exist "%SOURCE_DIR%\Build-Windows.bat" goto build_script_missing

echo.
echo Source downloaded successfully.
echo Starting the build from the downloaded folder...
echo.

pushd "%SOURCE_DIR%"
if errorlevel 1 goto folder_open_failed

call Build-Windows.bat
set "BUILD_EXIT_CODE=%ERRORLEVEL%"
popd

if not "%BUILD_EXIT_CODE%"=="0" goto build_failed

exit /b 0

:git_missing
echo ERROR: Git for Windows could not be found.
echo Install Git for Windows and ensure git.exe is available on PATH.
echo.
pause
exit /b 1

:cleanup_failed
echo ERROR: Could not remove the previous temporary download folder:
echo %WORK_DIR%
echo Close any programs using that folder and try again.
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
echo ERROR: The latest source could not be downloaded from GitHub.
echo This repository is private, so Git must be authenticated with an account
echo that has access to creepyLANguy/MouseJiggler.
echo Configure Git Credential Manager, or run "gh auth login" and
echo "gh auth setup-git" if you use the GitHub CLI.
echo.
pause
exit /b 1

:build_script_missing
echo ERROR: Build-Windows.bat was not present in the downloaded repository.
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
