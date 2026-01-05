# Check and Launch Flutter App on Android Device

Write-Host "Checking for connected Android devices..." -ForegroundColor Cyan

# Try to find ADB
$adbPath = $null
if (Test-Path "$env:LOCALAPPDATA\Android\Sdk\platform-tools\adb.exe") {
    $adbPath = "$env:LOCALAPPDATA\Android\Sdk\platform-tools\adb.exe"
} elseif (Test-Path "$env:ANDROID_HOME\platform-tools\adb.exe") {
    $adbPath = "$env:ANDROID_HOME\platform-tools\adb.exe"
} elseif (Get-Command adb -ErrorAction SilentlyContinue) {
    $adbPath = "adb"
}

if ($adbPath) {
    Write-Host "Found ADB at: $adbPath" -ForegroundColor Green
    Write-Host "`nConnected devices:" -ForegroundColor Yellow
    & $adbPath devices
} else {
    Write-Host "ADB not found. Please ensure Android SDK is installed." -ForegroundColor Red
}

Write-Host "`nChecking Flutter devices..." -ForegroundColor Cyan
flutter devices

Write-Host "`nAttempting to launch app on Android device..." -ForegroundColor Cyan
flutter run -d android

