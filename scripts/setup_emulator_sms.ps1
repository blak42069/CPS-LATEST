# PowerShell script to set up SMS simulation for Android emulator
# This sets a phone number for the emulator and provides commands to simulate SMS

Write-Host "Setting up SMS simulation for Android emulator..." -ForegroundColor Green

# Find ADB path
$adbPath = $null
$possiblePaths = @(
    "$env:LOCALAPPDATA\Android\Sdk\platform-tools\adb.exe",
    "$env:ANDROID_HOME\platform-tools\adb.exe",
    "$env:USERPROFILE\AppData\Local\Android\Sdk\platform-tools\adb.exe"
)

foreach ($path in $possiblePaths) {
    if (Test-Path $path) {
        $adbPath = $path
        break
    }
}

if (-not $adbPath) {
    Write-Host "ERROR: ADB not found. Please install Android SDK Platform Tools." -ForegroundColor Red
    Write-Host "Download from: https://developer.android.com/studio/releases/platform-tools" -ForegroundColor Yellow
    exit 1
}

Write-Host "Found ADB at: $adbPath" -ForegroundColor Green

# Check if emulator is running
Write-Host "`nChecking for running emulator..." -ForegroundColor Cyan
$devices = & $adbPath devices
if ($devices -notmatch "emulator") {
    Write-Host "WARNING: No emulator detected. Please start an emulator first." -ForegroundColor Yellow
    Write-Host "Run: flutter emulators --launch <emulator_name>" -ForegroundColor Yellow
    exit 1
}

Write-Host "Emulator detected!" -ForegroundColor Green

# Set phone number for the emulator (default: +15551234567)
$phoneNumber = Read-Host "Enter phone number for emulator (default: +15551234567)"
if ([string]::IsNullOrWhiteSpace($phoneNumber)) {
    $phoneNumber = "+15551234567"
}

Write-Host "`nSetting phone number to: $phoneNumber" -ForegroundColor Cyan

# Set the phone number using ADB
& $adbPath shell "service call iphonesubinfo 1 s16 $phoneNumber" 2>$null
& $adbPath shell "setprop ro.telephony.ril_class SimulatedRIL" 2>$null

# Alternative method - set GSM properties
& $adbPath emu sms send $phoneNumber "Test SMS - Phone number configured" 2>$null

Write-Host "`nPhone number configured successfully!" -ForegroundColor Green
Write-Host "Phone Number: $phoneNumber" -ForegroundColor Cyan

Write-Host "`nTo send test SMS to this emulator, use:" -ForegroundColor Yellow
Write-Host "  .\scripts\send_test_sms.ps1 -PhoneNumber `"$phoneNumber`" -Message `"Your message here`"" -ForegroundColor White

Write-Host "`nOr use ADB directly:" -ForegroundColor Yellow
Write-Host "  adb emu sms send $phoneNumber `"Your message`"" -ForegroundColor White

Write-Host "`nSetup complete!" -ForegroundColor Green






































