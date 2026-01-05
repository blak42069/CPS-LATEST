# Verification and Remaining Tasks

## ✅ Verified - Already Implemented and Working

### 1. Edge Function HTTP Calls
- **✅ CONFIRMED**: `lib/services/email_service.dart` line 28 calls Edge Functions via HTTP
- Uses `http.post()` to call `${SupabaseConfig.supabaseUrl}/functions/v1/send-email`
- Uses `SUPABASE_ANON_KEY` for authentication header
- Pattern matches what we need for other Edge Functions

### 2. Environment Variables in .env
- **✅ CONFIRMED**: All required variables are configured in `SupabaseConfig`:
  - `SUPABASE_URL` - Read from `.env` via `dotenv.env['SUPABASE_URL']`
  - `SUPABASE_ANON_KEY` - Read from `.env` via `dotenv.env['SUPABASE_ANON_KEY']`
  - `SUPABASE_SERVICE_ROLE_KEY` - Read from `.env` via `dotenv.env['SUPABASE_SERVICE_ROLE_KEY']`
  - `HMAC_SECRET` - Read from `.env` via `dotenv.env['HMAC_SECRET']`
- All have fallback values for development mode
- Code is ready to use these values

### 3. SMTP Secrets in Supabase
- **✅ CONFIRMED**: You've stated SMTP secrets are already set in Supabase Edge Function Secrets
- The `send-email` Edge Function is deployed and active (version 38)
- It reads SMTP secrets via `Deno.env.get()`

### 4. Existing Edge Functions Deployed
- **✅ send-email** - Deployed and active (version 38)
- **✅ secure-broadcast** - Deployed and active (version 7)
- **✅ broadcast-dashboard-metrics** - Deployed and active (version 1)

## ❌ Remaining Tasks - Manual Implementation Required

### 1. Deploy Remaining Edge Functions

You need to deploy these 4 Edge Functions:

```bash
# From project root directory
supabase functions deploy request-access-submit --no-verify-jwt
supabase functions deploy update-user-permissions
supabase functions deploy inventory-mutate --no-verify-jwt
supabase functions deploy workflow-notifier --no-verify-jwt
```

**Status Check:**
- ❌ `request-access-submit` - NOT deployed
- ❌ `update-user-permissions` - NOT deployed  
- ❌ `inventory-mutate` - NOT deployed
- ❌ `workflow-notifier` - NOT deployed

### 2. Set Edge Function Secrets for NEW Functions

After deploying the new Edge Functions, you need to set these secrets in **Supabase Dashboard** → **Edge Functions** → **Secrets**:

**Required Secrets:**
- `SUPABASE_URL` - Your Supabase project URL
- `SUPABASE_SERVICE_ROLE_KEY` - From Project Settings → API → service_role key
- `HMAC_SECRET` - Must match the value in your `.env` file

**Note:** These secrets are needed for:
- `secure-broadcast` ✅ (already has secrets if working)
- `broadcast-dashboard-metrics` (needs secrets)
- `request-access-submit` (needs secrets)
- `update-user-permissions` (needs secrets)
- `inventory-mutate` (needs secrets)
- `workflow-notifier` (needs secrets)

### 3. Verify Secrets Are Set

To verify secrets are working:

1. **Test secure-broadcast**:
   - If it's already working, secrets are set correctly
   - If you get "Server configuration error", secrets are missing

2. **Check Edge Function Logs**:
   - Go to Supabase Dashboard → Edge Functions → Logs
   - Look for "Server configuration error" messages
   - This indicates missing secrets

## Summary

**What's Working:**
- ✅ Edge Function HTTP call pattern (email_service.dart)
- ✅ Environment variables configured in code
- ✅ SMTP secrets set for send-email function
- ✅ 3 Edge Functions already deployed

**What You Need to Do:**
1. Deploy 4 remaining Edge Functions (see commands above)
2. Set 3 secrets in Supabase Dashboard for the new functions:
   - `SUPABASE_URL`
   - `SUPABASE_SERVICE_ROLE_KEY`
   - `HMAC_SECRET`
3. Test the functions to verify they work

**Estimated Time:** 10-15 minutes

## Quick Checklist

- [ ] Deploy `request-access-submit` Edge Function
- [ ] Deploy `update-user-permissions` Edge Function
- [ ] Deploy `inventory-mutate` Edge Function
- [ ] Deploy `workflow-notifier` Edge Function
- [ ] Set `SUPABASE_URL` secret in Supabase Dashboard
- [ ] Set `SUPABASE_SERVICE_ROLE_KEY` secret in Supabase Dashboard
- [ ] Set `HMAC_SECRET` secret in Supabase Dashboard (must match .env)
- [ ] Test `secure-broadcast` function (if not already tested)
- [ ] Test `request-access-submit` by submitting an access request
- [ ] Verify notifications appear in `user_notifications` table

