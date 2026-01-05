# Environment Variables Setup Guide

**Date:** 2025-01-08  
**Project:** CPS Smart Central

---

## 🚀 Quick Setup (5 minutes)

### Step 1: Create `.env` File

Create a `.env` file in the project root directory:

```bash
# Windows PowerShell
New-Item -Path .env -ItemType File

# Or manually create .env file in project root
```

### Step 2: Add Required Variables

Copy this template and fill in your values:

```env
# ============================================
# REQUIRED - App won't work without these
# ============================================
SUPABASE_URL=https://aseadzelqcuqtyywtevw.supabase.co
SUPABASE_ANON_KEY=your_anon_key_here
SUPABASE_SERVICE_ROLE_KEY=your_service_role_key_here

# ============================================
# OPTIONAL - App will work without these
# ============================================
APP_NAME=CPS Smart Central
APP_VERSION=1.0.0
PRIMARY_ADMIN_EMAIL=
HMAC_SECRET=
SMTP_HOST=
SMTP_PORT=587
SMTP_USER=
SMTP_PASSWORD=
FROM_EMAIL=
FROM_NAME=CPS Smart Central
CRON_SECRET=
```

### Step 3: Get Your Supabase Keys

1. Go to: https://supabase.com/dashboard/project/aseadzelqcuqtyywtevw/settings/api
2. Copy:
   - **Project URL** → `SUPABASE_URL`
   - **anon/public key** → `SUPABASE_ANON_KEY`
   - **service_role key** → `SUPABASE_SERVICE_ROLE_KEY`

### Step 4: Verify Setup

Run the app:
```bash
flutter run
```

Check console for:
- ✅ "Environment variables loaded successfully"
- ✅ "Supabase connection verified successfully"

If you see warnings about missing variables, that's okay for optional ones.

---

## 📋 Variable Reference

### Required Variables

| Variable | Description | Where to Get |
|----------|-------------|--------------|
| `SUPABASE_URL` | Supabase project URL | Supabase Dashboard → Settings → API |
| `SUPABASE_ANON_KEY` | Anonymous/public key | Supabase Dashboard → Settings → API |

### Optional Variables

| Variable | Description | Default |
|----------|-------------|---------|
| `SUPABASE_SERVICE_ROLE_KEY` | Service role key (admin ops) | Uses dev fallback in debug mode |
| `APP_NAME` | Application name | "CPS Smart Central" |
| `APP_VERSION` | Application version | "1.0.0" |
| `PRIMARY_ADMIN_EMAIL` | Primary admin email | Auto-detected |
| `HMAC_SECRET` | For secure edge functions | None (edge functions won't work) |
| `SMTP_HOST` | Email server host | None (email won't work) |
| `SMTP_PORT` | Email server port | None |
| `SMTP_USER` | Email username | None |
| `SMTP_PASSWORD` | Email password | None |
| `FROM_EMAIL` | Sender email address | None |
| `FROM_NAME` | Sender name | "CPS Smart Central" |
| `CRON_SECRET` | Cron job authentication | None (cron jobs won't work) |

---

## 🔒 Security Notes

### ✅ DO:
- ✅ Keep `.env` file local (never commit to git)
- ✅ Use different values for dev/staging/production
- ✅ Rotate secrets regularly
- ✅ Share `.env` securely if needed (use password manager)

### ❌ DON'T:
- ❌ Commit `.env` to version control (already in `.gitignore`)
- ❌ Share `.env` via email/chat
- ❌ Use production secrets in development
- ❌ Hardcode secrets in source code

---

## 🐛 Troubleshooting

### Issue: "SUPABASE_URL is required"

**Solution:** Create `.env` file with `SUPABASE_URL` variable.

### Issue (Windows desktop): `fatal error C1083: Cannot open include file: 'atlstr.h'`

This happens when building the Windows desktop app and the toolchain is missing the ATL/MFC headers required by `flutter_secure_storage_windows`.

**Fix (recommended): install the missing Visual Studio components**

1. Install **Visual Studio 2022** (Community is fine) or **Build Tools for Visual Studio 2022**.
2. Open **Visual Studio Installer** → **Modify**.
3. Select workload:
   - **Desktop development with C++**
4. In **Individual components**, ensure these are checked:
   - **MSVC v143 - VS 2022 C++ x64/x86 build tools**
   - **Windows 10/11 SDK** (any recent)
   - **C++ ATL for latest v143 build tools**
   - (If ATL is still missing) **C++ MFC for latest v143 build tools**
5. Install, then restart your terminal/IDE.

**Then rebuild**

```bash
flutter clean
flutter pub get
flutter run -d windows
```

### Issue: "Could not load .env file"

**Solution:** 
- Ensure `.env` file exists in project root
- Check file name is exactly `.env` (not `.env.txt`)
- Verify file is readable

### Issue: App works but shows warnings

**Solution:** 
- Warnings for optional variables are normal
- Add missing variables to `.env` if you need those features
- Required variables should not show warnings

### Issue: Connection fails

**Solution:**
- Verify `SUPABASE_URL` is correct
- Verify `SUPABASE_ANON_KEY` is correct
- Check internet connection
- Verify Supabase project is active

---

## 📝 Example `.env` File

```env
# Supabase Configuration
SUPABASE_URL=https://aseadzelqcuqtyywtevw.supabase.co
SUPABASE_ANON_KEY=eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZSIsInJlZiI6ImFzZWFkemVscWN1cXR5eXd0ZXZ3Iiwicm9sZSI6ImFub24iLCJpYXQiOjE3NjI4NzkxNzcsImV4cCI6MjA3ODIzOTE3N30.e8FnIBCWq_UK8Vmdt8JEfG8_JfQ3MKNrUIQ1zAar-Cc
SUPABASE_SERVICE_ROLE_KEY=eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZSIsInJlZiI6ImFzZWFkemVscWN1cXR5eXd0ZXZ3Iiwicm9sZSI6InNlcnZpY2Vfcm9sZSIsImlhdCI6MTc2Mjg3OTE3NywiZXhwIjoyMDc4MjM5MTc3fQ.28Wr6-1WepNfI5z3HtBXb--CFG0qJ1JMhYcgyPqKu4k

# App Configuration
APP_NAME=CPS Smart Central
APP_VERSION=1.0.0
```

---

## ✅ Verification Checklist

- [ ] `.env` file created in project root
- [ ] `SUPABASE_URL` set correctly
- [ ] `SUPABASE_ANON_KEY` set correctly
- [ ] `.env` is in `.gitignore` (should already be)
- [ ] App runs without connection errors
- [ ] Console shows "Environment variables loaded successfully"

---

## 🎯 Next Steps

1. Create `.env` file with required variables
2. Run the app to verify connection
3. Add optional variables as needed
4. Keep `.env` secure and never commit it

---

**Note:** The app will work in debug mode even without `.env` (uses fallbacks), but production builds require `.env` file with all required variables.

