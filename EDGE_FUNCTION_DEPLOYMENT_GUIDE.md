# Edge Function Deployment Guide

## Prerequisites

1. Ensure you have the Supabase CLI installed and linked to your project
2. Make sure your `.env` file contains the required secrets:
   - `SUPABASE_URL`
   - `SUPABASE_SERVICE_ROLE_KEY`
   - `HMAC_SECRET`

## Deploying Edge Functions

### Option 1: Using Supabase CLI (Recommended)

Run the following commands from the project root:

```bash
# Deploy secure-broadcast (already deployed via MCP)
supabase functions deploy secure-broadcast --no-verify-jwt

# Deploy broadcast-dashboard-metrics (already deployed via MCP)
supabase functions deploy broadcast-dashboard-metrics --no-verify-jwt

# Deploy request-access-submit (already deployed via MCP)
supabase functions deploy request-access-submit --no-verify-jwt

# Deploy update-user-permissions
supabase functions deploy update-user-permissions

# Deploy inventory-mutate (already deployed via MCP)
supabase functions deploy inventory-mutate --no-verify-jwt

# Deploy workflow-notifier (already deployed via MCP)
supabase functions deploy workflow-notifier --no-verify-jwt
```

### Option 2: Using Supabase Dashboard

1. Go to your Supabase project dashboard
2. Navigate to **Edge Functions** section
3. For each function, click **Deploy** and upload the function files

## Setting Edge Function Secrets

**IMPORTANT:** You must set these secrets in the Supabase Dashboard for the Edge Functions to work:

1. Go to your Supabase project dashboard
2. Navigate to **Edge Functions** → **Secrets**
3. Add the following secrets:

   - **SUPABASE_URL**: Your Supabase project URL (e.g., `https://xxxxx.supabase.co`)
   - **SUPABASE_SERVICE_ROLE_KEY**: Your Supabase service role key (found in Project Settings → API)
   - **HMAC_SECRET**: Must match the `HMAC_SECRET` value in your `.env` file

### How to Get Your Service Role Key

1. Go to **Project Settings** → **API**
2. Copy the **service_role** key (⚠️ Keep this secret!)
3. Paste it as the `SUPABASE_SERVICE_ROLE_KEY` secret

### Verifying Secrets

After setting secrets, you can verify they're working by:

1. Testing the `secure-broadcast` function with a simple request
2. Checking Edge Function logs in the Supabase Dashboard
3. Looking for "Server configuration error" messages (indicates missing secrets)

## Deployment Status

✅ **secure-broadcast** - Deployed via MCP  
✅ **broadcast-dashboard-metrics** - Deployed via MCP  
✅ **request-access-submit** - Deployed via MCP  
⏳ **update-user-permissions** - Needs deployment  
⏳ **inventory-mutate** - Needs deployment  
⏳ **workflow-notifier** - Needs deployment  

## Post-Deployment Checklist

- [ ] All Edge Functions deployed successfully
- [ ] All secrets set in Supabase Dashboard
- [ ] HMAC_SECRET matches between `.env` and Supabase Dashboard
- [ ] Test `secure-broadcast` function with a sample request
- [ ] Test `request-access-submit` by submitting an access request
- [ ] Verify notifications are being created in `user_notifications` table
- [ ] Check realtime channels are receiving broadcasts

## Troubleshooting

### "Server configuration error"
- Check that all three secrets are set in Supabase Dashboard
- Verify secret names match exactly (case-sensitive)

### "Invalid signature" errors
- Ensure `HMAC_SECRET` in `.env` matches the one in Supabase Dashboard
- Check that the secret hasn't been modified after deployment

### Functions not receiving requests
- Verify the function is deployed and active
- Check Edge Function logs in Supabase Dashboard
- Ensure CORS headers are properly configured

