@echo off
title OakWood Guardhouse System - 1-Click Launcher
color 0A
echo ============================================================
echo   OakWood Subdivision - Guardhouse Automated System (Docker)
echo ============================================================
echo.

:: 1. Start full Docker stack (Nginx + Laravel + MySQL + phpMyAdmin)
echo [1/3] Starting Docker services (Nginx, Laravel API, MySQL)...
cd /d "%~dp0"
docker compose up -d

:: 2. Start Python Camera Streamer and LPR Gate Service (Port 5000)
echo [2/3] Starting Tapo Camera Streamer and LPR Gate Controller...
start "OakWood LPR & Cameras" /min cmd /c "cd /d "%~dp0src" && python python/lpr_gate_controller.py"

:: 3. Wait for services to initialize
echo.
echo Waiting for services to initialize...
timeout /t 4 /nobreak >nul

:: 4. Launch in App / Kiosk Mode via Nginx on http://localhost
echo [3/3] Opening Guard Station Interface (http://localhost/login)...
start "" msedge --app=http://localhost/login >nul 2>&1 || start "" chrome --app=http://localhost/login >nul 2>&1 || start http://localhost/login

echo.
echo ============================================================
echo   OakWood Guardhouse System is now ONLINE at http://localhost
echo   Run STOP_GUARDHOUSE.bat when shutting down.
echo ============================================================
echo.
timeout /t 3 /nobreak >nul
