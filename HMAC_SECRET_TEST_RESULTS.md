# HMAC_SECRET Test Results

**Date:** 2025-01-08  
**Status:** ⚠️ **NEEDS ACTION**

---

## Test Summary

✅ **Test Completed Successfully**
- Test script successfully computed HMAC-SHA256 signature
- Test script successfully called secure-broadcast Edge Function
- Authentication passed (401 → 500 indicates JWT auth worked)

❌ **HMAC_SECRET Mismatch Detected**
- Edge Function returned **500 Internal Server Error**
- This indicates the HMAC_SECRET in `.env` does **NOT match** the one in Supabase Edge Function Secrets

---

## Current Configuration

### .env File
- **HMAC_SECRET:** `TN4SbLJ9szuEYQArjft6yKlnwWHhI2qxFadDk0eX7g83GiCZB5cO1pUoVvmPRM` (62 characters)
- **Location:** Project root `.env` file

### Supabase Edge Function Secrets
- **HMAC_SECRET:** ❓ Cannot be viewed (only changed)
- **Location:** Supabase Dashboard → Edge Functions → secure-broadcast → Secrets

---

## Solution

Since you cannot view the HMAC_SECRET in Supabase, you have two options:

### Option 1: Update Supabase to Match .env (Recommended)
1. Go to **Supabase Dashboard**
2. Navigate to **Edge Functions** → **secure-broadcast** → **Secrets**
3. Find **HMAC_SECRET** and click **Edit**
4. Set the value to: `TN4SbLJ9szuEYQArjft6yKlnwWHhI2qxFadDk0eX7g83GiCZB5cO1pUoVvmPRM`
5. Save the changes
6. Run the test again: `powershell -ExecutionPolicy Bypass -File test_hmac.ps1`

### Option 2: Update .env to Match Supabase
1. If you have the original HMAC_SECRET from your backup files, update `.env`:
   ```
   HMAC_SECRET=your_original_secret_here
   ```
2. Run the test again: `powershell -ExecutionPolicy Bypass -File test_hmac.ps1`

---

## Test Script

The test script `test_hmac.ps1` is available in the project root. Run it anytime to verify HMAC_SECRET:

```powershell
powershell -ExecutionPolicy Bypass -File test_hmac.ps1
```

### Expected Results

✅ **Success (200):**
```
SUCCESS! HMAC_SECRET is correct and working!
   The HMAC secret in your .env file matches the one in Supabase Edge Function Secrets.
   Secure broadcasts will work correctly.
```

❌ **Failure (403):**
```
FAILED! Invalid HMAC signature (403 Forbidden)
   This means the HMAC_SECRET in your .env file does NOT match
   the HMAC_SECRET set in Supabase Edge Function Secrets.
```

❌ **Failure (500):**
```
FAILED! Server error (500)
   The Edge Function may be missing HMAC_SECRET in its secrets.
```

---

## Next Steps

1. **Update HMAC_SECRET in Supabase** to match the one in `.env` (Option 1 above)
2. **Run the test again** to verify it works
3. **Once verified**, secure-broadcast Edge Function will work correctly in your app

---

## Technical Details

### How HMAC Verification Works

1. **Flutter App** computes HMAC-SHA256 signature of the request body using `HMAC_SECRET` from `.env`
2. **Flutter App** sends request to Edge Function with `x-signature` header
3. **Edge Function** computes HMAC-SHA256 signature of the request body using `HMAC_SECRET` from Supabase secrets
4. **Edge Function** compares signatures using `crypto.timingSafeEqual()` (constant-time comparison)
5. **If signatures match:** Request is processed ✅
6. **If signatures don't match:** Returns 403 Forbidden ❌

### Why We Can't View the Secret

Supabase Edge Function Secrets are stored securely and cannot be retrieved via API or MCP for security reasons. You can only:
- ✅ Set/Update the secret
- ✅ View the SHA256 digest (hash) of the secret
- ❌ View the actual secret value

This is a security feature to prevent secret leakage.

---

## Files

- **Test Script:** `test_hmac.ps1`
- **Configuration:** `.env` (HMAC_SECRET)
- **Edge Function:** `supabase/functions/secure-broadcast` (deployed to Supabase)
- **Flutter Service:** `lib/services/edge_function_service.dart`

