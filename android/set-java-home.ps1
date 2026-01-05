# PowerShell script to set JAVA_HOME correctly for Flutter builds
# Run this script if you encounter JAVA_HOME errors

Write-Host "=== Setting JAVA_HOME for Flutter Builds ===" -ForegroundColor Cyan
Write-Host ""

# Check if JDK 21 exists
$jdk21Path = "C:\Program Files\Java\jdk-21"
if (Test-Path $jdk21Path) {
    Write-Host "Found JDK 21 at: $jdk21Path" -ForegroundColor Green
    
    # Set for current session
    $env:JAVA_HOME = $jdk21Path
    $env:PATH = "$jdk21Path\bin;$env:PATH"
    
    # Set permanently for user
    try {
        [System.Environment]::SetEnvironmentVariable('JAVA_HOME', $jdk21Path, [System.EnvironmentVariableTarget]::User)
        Write-Host "JAVA_HOME set permanently for user account" -ForegroundColor Green
    } catch {
        Write-Host "Warning: Could not set JAVA_HOME permanently. Error: $_" -ForegroundColor Yellow
        Write-Host "You may need to run PowerShell as Administrator" -ForegroundColor Yellow
    }
    
    Write-Host ""
    Write-Host "=== Verification ===" -ForegroundColor Cyan
    Write-Host "JAVA_HOME: $env:JAVA_HOME" -ForegroundColor Green
    Write-Host "Java version:"
    java -version 2>&1 | Select-Object -First 3
    
    Write-Host ""
    Write-Host "=== Next Steps ===" -ForegroundColor Cyan
    Write-Host "1. Close and reopen your terminal/IDE for changes to take effect" -ForegroundColor Yellow
    Write-Host "2. Run: flutter build apk --release" -ForegroundColor Yellow
    Write-Host ""
    
} else {
    Write-Host "ERROR: JDK 21 not found at: $jdk21Path" -ForegroundColor Red
    Write-Host ""
    Write-Host "Please install JDK 21 or update the path in this script." -ForegroundColor Yellow
    
    # Try to find any Java installation
    Write-Host ""
    Write-Host "Searching for Java installations..." -ForegroundColor Cyan
    $javaInstallations = Get-ChildItem "C:\Program Files\Java" -ErrorAction SilentlyContinue | Where-Object { $_.PSIsContainer }
    if ($javaInstallations) {
        Write-Host "Found Java installations:" -ForegroundColor Green
        $javaInstallations | ForEach-Object { Write-Host "  - $($_.FullName)" -ForegroundColor White }
    } else {
        Write-Host "No Java installations found in C:\Program Files\Java" -ForegroundColor Red
    }
}

Write-Host ""
Write-Host "Press any key to exit..."
$null = $Host.UI.RawUI.ReadKey("NoEcho,IncludeKeyDown")

