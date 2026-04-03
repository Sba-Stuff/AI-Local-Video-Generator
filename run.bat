@echo off
title Short Video Creator - Interactive Menu
color 0A

:menu
cls
echo ===============================================
echo     Short Video Creator - Local LLM Edition
echo ===============================================
echo.
echo [1] Auto-generate topic (LLM chooses)
echo [2] Enter custom topic
echo [3] Custom topic + advanced settings
echo [4] Exit
echo.
set /p choice="Select option (1-4): "

if "%choice%"=="1" goto auto
if "%choice%"=="2" goto custom
if "%choice%"=="3" goto advanced
if "%choice%"=="4" exit /b
goto menu

:auto
cls
echo Running with auto-generated topic...
echo.
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "Create-ShortVideo-Local.ps1"
goto end

:custom
cls
set /p topic="Enter your video topic (e.g., 'mountain hiking', 'cooking pasta'): "
echo.
echo Running with topic: %topic%
echo.
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "Create-ShortVideo-Local.ps1" -Topic "%topic%"
goto end

:advanced
cls
echo Advanced Settings
echo =================
set /p topic="Enter video topic (or press Enter for auto): "
set /p duration="Video length in seconds (default 25): "
set /p clips="Number of video clips (default 3): "

if "%duration%"=="" set duration=25
if "%clips%"=="" set clips=3

echo.
echo Running with:
echo   Topic: %topic%
echo   Duration: %duration% seconds
echo   Clips: %clips%
echo.

if "%topic%"=="" (
    powershell.exe -NoProfile -ExecutionPolicy Bypass -File "Create-ShortVideo-Local.ps1" -VideoLengthSeconds %duration% -MaxClips %clips%
) else (
    powershell.exe -NoProfile -ExecutionPolicy Bypass -File "Create-ShortVideo-Local.ps1" -Topic "%topic%" -VideoLengthSeconds %duration% -MaxClips %clips%
)
goto end

:end
echo.
echo ===============================================
echo Video creation completed!
echo Check for output_video.mp4 in current folder
echo ===============================================
pause