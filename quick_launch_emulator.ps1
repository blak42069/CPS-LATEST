# Quick Launch Android Emulator

$sdkPath = "$env:LOCALAPPDATA\Android\Sdk"
$emulatorPath = "$sdkPath\emulator\emulator.exe"

if (-not (Test-Path $emulatorPath)) {
    Write-Host "ERROR: Emulator not found at $emulatorPath" -ForegroundColor Red
    Write-Host "Please ensure Android Studio and Android SDK are installed." -ForegroundColor Yellow
    exit 1
}

Write-Host "Listing available AVDs..." -ForegroundColor Cyan
$avds = & $emulatorPath -list-avds

if (-not $avds -or $avds.Count -eq 0) {
    Write-Host "ERROR: No AVDs found. Please create an emulator in Android Studio:" -ForegroundColor Red
    Write-Host "  1. Open Android Studio" -ForegroundColor Yellow
    Write-Host "  2. Tools > Device Manager" -ForegroundColor Yellow
    Write-Host "  3. Create Virtual Device" -ForegroundColor Yellow
    exit 1
}

Write-Host "`nAvailable emulators:" -ForegroundColor Green
for ($i = 0; $i -lt $avds.Count; $i++) {
    Write-Host "  [$i] $($avds[$i])" -ForegroundColor Yellow
}

$avdToLaunch = $avds[0]
if ($avds.Count -gt 1) {
    Write-Host "`nLaunching first emulator: $avdToLaunch" -ForegroundColor Cyan
} else {
    Write-Host "`nLaunching: $avdToLaunch" -ForegroundColor Cyan
}

# Launch emulator
Write-Host "Starting emulator (this may take 30-60 seconds)..." -ForegroundColor Cyan
Start-Process -FilePath $emulatorPath -ArgumentList "-avd", $avdToLaunch

Write-Host "`nWaiting for emulator to boot..." -ForegroundColor Cyan
$adbPath = "$sdkPath\platform-tools\adb.exe"
$maxWait = 180
$waited = 0

while ($waited -lt $maxWait) {
    Start-Sleep -Seconds 3
    $waited += 3
    $devices = & $adbPath devices 2>&1
    if ($devices -match "emulator.*device") {
        Write-Host "`nEmulator is ready! Device detected." -ForegroundColor Green
        Write-Host "`nNow launching Flutter app..." -ForegroundColor Cyan
        flutter run -d android
        exit 0
    }
    Write-Host "." -NoNewline
}

Write-Host "`nTimeout waiting for emulator. Please check if emulator window opened." -ForegroundColor Yellow
Write-Host "You can manually run: flutter run -d android" -ForegroundColor Yellow

