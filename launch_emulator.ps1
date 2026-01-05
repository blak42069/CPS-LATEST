# Launch Android Emulator and Flutter App

Write-Host "Finding Android SDK..." -ForegroundColor Cyan

# Find emulator path
$emulatorPath = $null
$sdkPath = $null

if (Test-Path "$env:LOCALAPPDATA\Android\Sdk") {
    $sdkPath = "$env:LOCALAPPDATA\Android\Sdk"
} elseif ($env:ANDROID_HOME) {
    $sdkPath = $env:ANDROID_HOME
}

if ($sdkPath) {
    $emulatorPath = Join-Path $sdkPath "emulator\emulator.exe"
    Write-Host "SDK found at: $sdkPath" -ForegroundColor Green
} else {
    Write-Host "Android SDK not found. Please install Android Studio." -ForegroundColor Red
    exit 1
}

# List available AVDs
Write-Host "`nChecking for available emulators..." -ForegroundColor Cyan
if (Test-Path $emulatorPath) {
    $avds = & $emulatorPath -list-avds
    if ($avds) {
        Write-Host "Available emulators:" -ForegroundColor Green
        $avds | ForEach-Object { Write-Host "  - $_" -ForegroundColor Yellow }
        
        # Use first available AVD
        $avdName = $avds[0]
        Write-Host "`nStarting emulator: $avdName" -ForegroundColor Cyan
        
        # Start emulator in background
        Start-Process -FilePath $emulatorPath -ArgumentList "-avd", $avdName -WindowStyle Minimized
        
        Write-Host "Waiting for emulator to boot..." -ForegroundColor Cyan
        Start-Sleep -Seconds 10
        
        # Wait for device to be ready
        $adbPath = Join-Path $sdkPath "platform-tools\adb.exe"
        $maxWait = 120
        $waited = 0
        while ($waited -lt $maxWait) {
            $devices = & $adbPath devices
            if ($devices -match "emulator.*device") {
                Write-Host "Emulator is ready!" -ForegroundColor Green
                break
            }
            Start-Sleep -Seconds 2
            $waited += 2
            Write-Host "." -NoNewline
        }
        Write-Host ""
        
        # Launch Flutter app
        Write-Host "`nLaunching Flutter app on emulator..." -ForegroundColor Cyan
        flutter run -d android
    } else {
        Write-Host "No AVDs found. Please create an emulator in Android Studio." -ForegroundColor Red
    }
} else {
    Write-Host "Emulator executable not found at: $emulatorPath" -ForegroundColor Red
}

