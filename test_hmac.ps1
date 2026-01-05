# Test HMAC_SECRET by calling secure-broadcast Edge Function
# This script computes HMAC-SHA256 signature and tests it against Supabase

Write-Host "Testing HMAC_SECRET Configuration" -ForegroundColor Cyan
Write-Host ""

# Load .env file
$envFile = ".env"
if (-not (Test-Path $envFile)) {
    Write-Host ".env file not found" -ForegroundColor Red
    exit 1
}

Write-Host ".env file found" -ForegroundColor Green
Write-Host ""

# Read environment variables
$envContent = Get-Content $envFile
$supabaseUrl = ($envContent | Select-String "SUPABASE_URL=" | ForEach-Object { $_.Line -replace "SUPABASE_URL=", "" }).Trim()
$supabaseAnonKey = ($envContent | Select-String "SUPABASE_ANON_KEY=" | ForEach-Object { $_.Line -replace "SUPABASE_ANON_KEY=", "" }).Trim()
$hmacSecret = ($envContent | Select-String "HMAC_SECRET=" | ForEach-Object { $_.Line -replace "HMAC_SECRET=", "" }).Trim()

if ([string]::IsNullOrEmpty($hmacSecret)) {
    Write-Host "HMAC_SECRET not found in .env file" -ForegroundColor Red
    exit 1
}

Write-Host "Configuration:" -ForegroundColor Yellow
Write-Host "   SUPABASE_URL: $supabaseUrl"
Write-Host "   HMAC_SECRET: $($hmacSecret.Substring(0, 8))...$($hmacSecret.Substring($hmacSecret.Length - 8)) ($($hmacSecret.Length) chars)"
Write-Host ""

# Prepare test payload
$testPayload = @{
    topic = "test:hmac:verification"
    event = "test_event"
    payload = @{
        message = "HMAC secret verification test"
        timestamp = (Get-Date).ToUniversalTime().ToString("yyyy-MM-ddTHH:mm:ss.fffZ")
    }
    privateChannel = $false
} | ConvertTo-Json -Compress

Write-Host "Test Request:" -ForegroundColor Yellow
Write-Host "   Topic: test:hmac:verification"
Write-Host "   Event: test_event"
Write-Host ""

# Compute HMAC-SHA256 signature using .NET
$hmac = New-Object System.Security.Cryptography.HMACSHA256
$hmac.Key = [System.Text.Encoding]::UTF8.GetBytes($hmacSecret)
$signatureBytes = $hmac.ComputeHash([System.Text.Encoding]::UTF8.GetBytes($testPayload))
$signature = [System.BitConverter]::ToString($signatureBytes).Replace("-", "").ToLower()

Write-Host "HMAC Signature:" -ForegroundColor Yellow
Write-Host "   $signature"
Write-Host ""

# Call secure-broadcast Edge Function
Write-Host "Calling secure-broadcast Edge Function..." -ForegroundColor Cyan

try {
    $headers = @{
        "Content-Type" = "application/json"
        "Authorization" = "Bearer $supabaseAnonKey"
        "x-signature" = $signature
    }

    Write-Host "Request Headers:" -ForegroundColor Yellow
    Write-Host "   Content-Type: application/json"
    Write-Host "   Authorization: Bearer $($supabaseAnonKey.Substring(0, 20))..."
    Write-Host "   x-signature: $signature"
    Write-Host ""
    Write-Host "Request Body:" -ForegroundColor Yellow
    Write-Host "   $testPayload"
    Write-Host ""

    $response = Invoke-WebRequest -Uri "$supabaseUrl/functions/v1/secure-broadcast" `
        -Method Post `
        -Headers $headers `
        -Body $testPayload `
        -ContentType "application/json" `
        -ErrorAction Stop

    $statusCode = $response.StatusCode
    $responseBody = $response.Content

    Write-Host "Response Status: $statusCode" -ForegroundColor Green
    Write-Host "Response Body: $responseBody" -ForegroundColor Green
    Write-Host ""
    
    if ($statusCode -eq 200) {
        Write-Host "SUCCESS! HMAC_SECRET is correct and working!" -ForegroundColor Green
        Write-Host "   The HMAC secret in your .env file matches the one in Supabase Edge Function Secrets." -ForegroundColor Green
        Write-Host "   Secure broadcasts will work correctly." -ForegroundColor Green
        exit 0
    }
    else {
        Write-Host "Unexpected status code: $statusCode" -ForegroundColor Yellow
        Write-Host "   Response: $responseBody" -ForegroundColor Yellow
        exit 1
    }
}
catch {
    $statusCode = $_.Exception.Response.StatusCode.value__
    $errorBody = $_.Exception.Response.Content
    
    if ($null -eq $errorBody) {
        $errorBody = $_.Exception.Message
    }

    Write-Host "Response Status: $statusCode" -ForegroundColor Red
    Write-Host "Response Body: $errorBody" -ForegroundColor Red
    Write-Host ""

    if ($statusCode -eq 403) {
        Write-Host "FAILED! Invalid HMAC signature (403 Forbidden)" -ForegroundColor Red
        Write-Host "   This means the HMAC_SECRET in your .env file does NOT match" -ForegroundColor Red
        Write-Host "   the HMAC_SECRET set in Supabase Edge Function Secrets." -ForegroundColor Red
        Write-Host ""
        Write-Host "   Solution:" -ForegroundColor Yellow
        Write-Host "   1. Go to Supabase Dashboard -> Edge Functions -> Secrets" -ForegroundColor Yellow
        Write-Host "   2. Update HMAC_SECRET to match: $($hmacSecret.Substring(0, 16))..." -ForegroundColor Yellow
        Write-Host "   3. Or update your .env file with the correct HMAC_SECRET" -ForegroundColor Yellow
        exit 1
    }
    elseif ($statusCode -eq 401) {
        Write-Host "FAILED! Missing signature (401 Unauthorized)" -ForegroundColor Red
        Write-Host "   This should not happen - signature was computed correctly." -ForegroundColor Red
        exit 1
    }
    elseif ($statusCode -eq 500) {
        Write-Host "FAILED! Server error (500)" -ForegroundColor Red
        Write-Host "   The Edge Function may be missing HMAC_SECRET in its secrets." -ForegroundColor Red
        Write-Host "   Check Supabase Dashboard -> Edge Functions -> secure-broadcast -> Secrets" -ForegroundColor Yellow
        exit 1
    }
    else {
        Write-Host "Unexpected response: $statusCode" -ForegroundColor Yellow
        Write-Host "   Response: $errorBody" -ForegroundColor Yellow
        exit 1
    }
}

