@echo off
REM CPS Quote & Invoice - Build and Deploy Script (Windows)
REM This script builds the Flutter Web app and prepares it for deployment

setlocal enabledelayedexpansion

REM Configuration
set BUILD_DIR=build\web
set DEPLOY_DIR=%1
if "%DEPLOY_DIR%"=="" set DEPLOY_DIR=.

REM Get timestamp
for /f "tokens=2-4 delims=/ " %%a in ('date /t') do (set mydate=%%c%%a%%b)
for /f "tokens=1-2 delims=/:" %%a in ('time /t') do (set mytime=%%a%%b)
set TIMESTAMP=%mydate%_%mytime%
set BACKUP_DIR=backups\backup_%TIMESTAMP%

echo.
echo ===== CPS Quote Invoice - Build and Deploy =====
echo.

REM Step 1: Clean previous build
echo Step 1: Cleaning previous build...
call flutter clean
if exist %BUILD_DIR% rmdir /s /q %BUILD_DIR%

REM Step 2: Get dependencies
echo Step 2: Getting dependencies...
call flutter pub get

REM Step 3: Build for web
echo Step 3: Building for web (release mode)...
call flutter build web --release

REM Step 4: Verify build
echo Step 4: Verifying build...
if not exist %BUILD_DIR% (
    echo ERROR: Build failed! Directory %BUILD_DIR% not found.
    exit /b 1
)

if not exist %BUILD_DIR%\index.html (
    echo ERROR: Build failed! index.html not found.
    exit /b 1
)

echo Build successful!
echo.

REM Step 5: Copy web server configs
echo Step 5: Copying web server configurations...
copy web\.htaccess %BUILD_DIR%\ >nul
copy web\nginx.conf %BUILD_DIR%\ >nul

REM Step 6: Generate build info
echo Step 6: Generating build information...
(
    echo Build Information
    echo =================
    echo Build Date: %date% %time%
    echo Build Mode: Release
    echo Build Directory: %BUILD_DIR%
    echo.
    echo Files Included:
    echo - index.html (Flutter Web entry point^)
    echo - main.dart.js (Compiled Dart code^)
    echo - flutter_service_worker.js (Service worker for PWA^)
    echo - manifest.json (PWA manifest^)
    echo - .htaccess (Apache configuration^)
    echo - nginx.conf (Nginx configuration^)
    echo.
    echo Deployment Instructions:
    echo 1. Copy all files from %BUILD_DIR% to your web server
    echo 2. For Apache: Ensure .htaccess is in the root directory
    echo 3. For Nginx: Include nginx.conf in your server configuration
    echo 4. Update domain names in web server configs
    echo 5. Enable HTTPS with SSL certificate
    echo 6. Test at: https://yourdomain.com
    echo.
    echo For detailed instructions, see: DEPLOYMENT_GUIDE.md
) > %BUILD_DIR%\BUILD_INFO.txt

REM Step 7: Display build statistics
echo.
echo Step 7: Build Statistics
echo Build directory: %BUILD_DIR%
echo.

REM Step 8: Summary
echo.
echo ===== Build Complete =====
echo.
echo Build output directory: %BUILD_DIR%
echo.
echo Next steps:
echo 1. Review the build output in: %BUILD_DIR%
echo 2. Test locally: flutter run -d chrome
echo 3. Deploy to your web server
echo 4. Update domain names in .htaccess and nginx.conf
echo 5. Enable HTTPS with SSL certificate
echo.
echo For detailed deployment instructions, see: web\DEPLOYMENT_GUIDE.md
echo.

REM Optional: Copy to deploy directory if specified
if not "%DEPLOY_DIR%"=="." (
    echo Copying to deploy directory: %DEPLOY_DIR%
    if not exist %DEPLOY_DIR% mkdir %DEPLOY_DIR%
    xcopy %BUILD_DIR%\* %DEPLOY_DIR%\ /E /I /Y >nul
    echo Files copied successfully!
)

echo Done!
echo.
pause

