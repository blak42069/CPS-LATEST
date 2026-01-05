# PowerShell script to send test SMS to Android emulator
param(
    [Parameter(Mandatory=$false)]
    [string]$PhoneNumber = "+15551234567",
    
    [Parameter(Mandatory=$true)]
    [string]$Message,
    
    [Parameter(Mandatory=$false)]
    [string]$FromNumber = "+15559876543"
)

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
    exit 1
}

# Check if emulator is running
$devices = & $adbPath devices
if ($devices -notmatch "emulator") {
    Write-Host "ERROR: No emulator detected. Please start an emulator first." -ForegroundColor Red
    exit 1
}

Write-Host "Sending SMS to $PhoneNumber..." -ForegroundColor Cyan
Write-Host "From: $FromNumber" -ForegroundColor Gray
Write-Host "Message: $Message" -ForegroundColor Gray

# Send SMS using ADB
$result = & $adbPath emu sms send $FromNumber $Message 2>&1

if ($LASTEXITCODE -eq 0) {
    Write-Host "`nSMS sent successfully!" -ForegroundColor Green
    Write-Host "Check your emulator's Messages app to see the SMS." -ForegroundColor Yellow
} else {
    Write-Host "`nFailed to send SMS. Error: $result" -ForegroundColor Red
    Write-Host "`nTrying alternative method..." -ForegroundColor Yellow
    
    # Alternative: Use gsm command
    & $adbPath shell "am start -a android.intent.action.SENDTO -d sms:$PhoneNumber --es sms_body `"$Message`" --ez exit_on_sent true" 2>$null
    
    Write-Host "SMS dialog opened. You may need to manually send it." -ForegroundColor Yellow
}






































