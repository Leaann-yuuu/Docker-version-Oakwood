@echo off
title OakWood Guardhouse System - Shutdown
color 0C
echo ============================================================
echo   Stopping OakWood Guardhouse Services...
echo ============================================================
echo.

echo [1/2] Stopping Camera Streamer and LPR Service (python.exe)...
taskkill /F /IM python.exe >nul 2>&1

echo [2/2] Stopping Docker Compose stack (Nginx, Laravel, MySQL, phpMyAdmin)...
cd /d "%~dp0"
docker compose stop

echo.
echo All OakWood Guardhouse services have been stopped cleanly.
echo (Your MySQL database volume is safely preserved.)
echo.
pause
