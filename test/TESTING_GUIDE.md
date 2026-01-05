# 🧪 Comprehensive Testing Guide

## Phase 1-3 Implementation Testing

This guide provides step-by-step instructions for testing all implemented features from Phases 1-3.

---

## 📋 Pre-Testing Checklist

### ✅ Environment Setup
- [ ] Flutter app is running
- [ ] Supabase connection is active
- [ ] SMTP settings configured in Supabase Edge Function:
  - `SMTP_HOST`
  - `SMTP_PORT`
  - `SMTP_USER`
  - `SMTP_PASSWORD`
  - `FROM_EMAIL`
  - `FROM_NAME`

### ✅ Test User Setup
- [ ] Have at least 3 test users with different roles:
  - Super Admin
  - Admin
  - Regular User (with email)
  - Regular User (without email)

---

## 🔐 PHASE 1: Notification Templates Testing

### Test 1.1: Verify Default Templates Exist

**Steps:**
1. Log in as Super Admin
2. Navigate to **System Administration** → **Notification Template Management**
3. Verify the following 7 templates are present:

| # | Template Name | Category | Trigger Event | Status |
|---|---------------|----------|---------------|--------|
| 1 | Quote Created | quote | quote_created | Active |
| 2 | Quote Approved | quote | quote_approved | Active |
| 3 | Quote Rejected | quote | quote_rejected | Active |
| 4 | User Access Approved | user | user_approved | Active |
| 5 | User Access Rejected | user | user_rejected | Active |
| 6 | **Password Reset** | user | password_reset | Active |
| 7 | System Maintenance | system | maintenance_scheduled | Active |

**Expected Result:**
- ✅ All 7 templates visible
- ✅ All marked as "System Template"
- ✅ All marked as "Active"
- ✅ Cannot delete system templates

**Status:** [ ] Pass [ ] Fail

---

### Test 1.2: View Password Reset Template

**Steps:**
1. Click on "Password Reset" template
2. Verify template content

**Expected Content:**
- **Title:** "Your Password Has Been Reset"
- **Body:** Contains `{{new_pin}}` variable
- **Category:** user
- **Trigger Event:** password_reset
- **Action URL:** /login

**Status:** [ ] Pass [ ] Fail

---

### Test 1.3: Create Custom Template

**Steps:**
1. Click "Create Template" button
2. Fill in:
   - Name: "Test Custom Template"
   - Description: "Testing custom template creation"
   - Category: custom
   - Trigger Event: test_event
   - Title: "Test {{variable}}"
   - Body: "This is a test"
3. Save template

**Expected Result:**
- ✅ Template created successfully
- ✅ Appears in template list
- ✅ Marked as "User Template" (not system)
- ✅ Can be edited
- ✅ Can be deleted

**Status:** [ ] Pass [ ] Fail

---

### Test 1.4: Filter Templates by Category

**Steps:**
1. Use category filter dropdown
2. Select "quote"
3. Verify only quote templates shown (3 templates)
4. Select "user"
5. Verify only user templates shown (3 templates)

**Expected Result:**
- ✅ Filtering works correctly
- ✅ Template count updates

**Status:** [ ] Pass [ ] Fail

---

## 🔑 PHASE 2: Reset Password UI Testing

### Test 2.1: Verify Reset PIN Button Exists

**Steps:**
1. Log in as Admin or Super Admin
2. Navigate to **Admin Panel** → **Users** tab
3. Locate any user in the list
4. Verify "Reset PIN" button is visible

**Expected Result:**
- ✅ Button visible with lock_reset icon
- ✅ Button is teal color
- ✅ Tooltip shows "Reset PIN"

**Status:** [ ] Pass [ ] Fail

---

### Test 2.2: Test Reset Password Dialog

**Steps:**
1. Click "Reset PIN" button on a user
2. Dialog should open

**Verify Dialog Contains:**
- ✅ User name in title
- ✅ Generated 4-digit PIN (hidden by default)
- ✅ Eye icon to show/hide PIN
- ✅ Refresh icon to regenerate PIN
- ✅ Warning message about password replacement
- ✅ Cancel button
- ✅ "Reset Password" button

**Status:** [ ] Pass [ ] Fail

---

### Test 2.3: Test PIN Visibility Toggle

**Steps:**
1. Open reset password dialog
2. PIN should show as "••••"
3. Click eye icon
4. PIN should show as 4 digits (e.g., "1234")
5. Click eye icon again
6. PIN should hide again

**Expected Result:**
- ✅ Toggle works smoothly
- ✅ PIN is readable when shown
- ✅ PIN is hidden when toggled off

**Status:** [ ] Pass [ ] Fail

---

### Test 2.4: Test PIN Regeneration

**Steps:**
1. Open reset password dialog
2. Note the current PIN (show it)
3. Click refresh icon
4. Verify PIN changes to a different number

**Expected Result:**
- ✅ New PIN is generated
- ✅ New PIN is different from previous
- ✅ New PIN is 4 digits
- ✅ All digits are numbers

**Status:** [ ] Pass [ ] Fail

---

### Test 2.5: Test PIN Reset Confirmation

**Steps:**
1. Open reset password dialog
2. Click "Reset Password" button
3. Wait for success dialog

**Expected Result:**
- ✅ Success dialog appears
- ✅ Shows "Password Reset Successful"
- ✅ Displays the new PIN prominently
- ✅ PIN is large and easy to read
- ✅ Copy icon is present
- ✅ Security message shown

**Status:** [ ] Pass [ ] Fail

---

### Test 2.6: Test Copy PIN to Clipboard

**Steps:**
1. After successful reset, click copy icon
2. Paste into a text editor

**Expected Result:**
- ✅ "PIN copied to clipboard" message appears
- ✅ Pasted text matches the displayed PIN
- ✅ PIN is exactly 4 digits

**Status:** [ ] Pass [ ] Fail

---

### Test 2.7: Test Permission Check

**Steps:**
1. Log in as a user WITHOUT resetUserPassword permission
2. Navigate to Users tab
3. Try to click "Reset PIN" button

**Expected Result:**
- ✅ Button should be disabled OR
- ✅ Error message: "No permission to reset user passwords"

**Status:** [ ] Pass [ ] Fail

---

## 📧 PHASE 3: Email Notification Testing

### Test 3.1: Test Email Delivery (User with Email)

**Steps:**
1. Reset password for a user who HAS an email address
2. Complete the reset process
3. Check the user's email inbox

**Expected Email Content:**
- ✅ From: "CPS Smart Central"
- ✅ Subject: "Your PIN has been reset - CPS Smart Central"
- ✅ Professional HTML styling
- ✅ Orange/CPS branding colors
- ✅ User's name in greeting
- ✅ New PIN displayed in large box
- ✅ Administrator name who reset it
- ✅ Security warnings:
  - Change PIN after login
  - Don't share PIN
  - Contact admin if unexpected
- ✅ Company footer

**Status:** [ ] Pass [ ] Fail

**Notes:** _____________________________________

---

### Test 3.2: Test Email Timing

**Steps:**
1. Reset password
2. Note the time
3. Check when email arrives

**Expected Result:**
- ✅ Email arrives within 1-2 minutes
- ✅ If not in inbox, check spam folder

**Delivery Time:** _______ minutes

**Status:** [ ] Pass [ ] Fail

---

### Test 3.3: Test Error Handling (User without Email)

**Steps:**
1. Reset password for a user WITHOUT an email address
2. Complete the reset process

**Expected Result:**
- ✅ PIN reset succeeds
- ✅ Success dialog shows
- ✅ No email error shown to admin
- ✅ Check console logs for email error (should be logged)

**Status:** [ ] Pass [ ] Fail

---

### Test 3.4: Test Email HTML Rendering

**Steps:**
1. Open received email
2. Verify HTML renders correctly

**Check:**
- ✅ Header has orange gradient background
- ✅ PIN box has border and stands out
- ✅ Text is readable
- ✅ No broken images
- ✅ Footer is present
- ✅ Responsive on mobile (if checking on phone)

**Status:** [ ] Pass [ ] Fail

---

### Test 3.5: Test SMTP Configuration

**Steps:**
1. In Supabase Dashboard, go to Edge Functions
2. Select "send-email" function
3. Check environment variables

**Verify:**
- ✅ SMTP_HOST is set
- ✅ SMTP_PORT is set (usually 587)
- ✅ SMTP_USER is set
- ✅ SMTP_PASSWORD is set
- ✅ FROM_EMAIL is set
- ✅ FROM_NAME is set (optional)

**Status:** [ ] Pass [ ] Fail

---

## 🔄 Integration Tests

### Test INT-1: Complete End-to-End Flow

**Steps:**
1. Log in as Super Admin
2. Navigate to Users tab
3. Select a test user with email
4. Click "Reset PIN"
5. View generated PIN
6. Regenerate PIN once
7. Copy PIN to clipboard
8. Confirm reset
9. Verify success dialog
10. Check user's email
11. Verify email received
12. Try logging in as that user with new PIN

**Expected Result:**
- ✅ All steps complete without errors
- ✅ Email received with correct PIN
- ✅ User can log in with new PIN
- ✅ Old PIN no longer works

**Status:** [ ] Pass [ ] Fail

---

### Test INT-2: Multiple Concurrent Resets

**Steps:**
1. Reset password for User A
2. Immediately reset password for User B
3. Reset password for User C
4. Check all three emails

**Expected Result:**
- ✅ All three resets succeed
- ✅ All three emails sent
- ✅ Each email has correct PIN for that user
- ✅ No PIN mixups

**Status:** [ ] Pass [ ] Fail

---

### Test INT-3: Database Verification

**Steps:**
1. Before reset: Note user's PIN in database
2. Perform reset
3. Check database again

**Verify in Supabase:**
```sql
SELECT id, full_name, pin, failed_attempts, is_locked 
FROM users 
WHERE id = '<user_id>';
```

**Expected Result:**
- ✅ PIN changed to new value
- ✅ `failed_attempts` reset to 0
- ✅ `is_locked` set to false
- ✅ `locked_until` set to null

**Status:** [ ] Pass [ ] Fail

---

## 🛡️ Security Tests

### Test SEC-1: Permission Enforcement

**Test as each role:**

| Role | Can Reset Password? | Expected |
|------|-------------------|----------|
| Super Admin | Yes | ✅ |
| Admin | Yes | ✅ |
| Manager | No | ❌ |
| Sales Rep | No | ❌ |
| Viewer | No | ❌ |

**Status:** [ ] Pass [ ] Fail

---

### Test SEC-2: PIN Security

**Verify:**
- ✅ PIN is 4 digits only
- ✅ PIN uses Random.secure() (cryptographically secure)
- ✅ PIN is not predictable
- ✅ PIN is not logged in plain text
- ✅ Old PIN is immediately invalidated

**Status:** [ ] Pass [ ] Fail

---

### Test SEC-3: Email Security

**Verify:**
- ✅ Email only sent to user's registered email
- ✅ No CC or BCC to other addresses
- ✅ Email contains security warnings
- ✅ Email mentions who reset the password
- ✅ User is advised to change PIN

**Status:** [ ] Pass [ ] Fail

---

## 📊 Test Summary

### Results

| Phase | Tests | Passed | Failed | Skipped |
|-------|-------|--------|--------|---------|
| Phase 1 | 4 | ___ | ___ | ___ |
| Phase 2 | 7 | ___ | ___ | ___ |
| Phase 3 | 5 | ___ | ___ | ___ |
| Integration | 3 | ___ | ___ | ___ |
| Security | 3 | ___ | ___ | ___ |
| **TOTAL** | **22** | ___ | ___ | ___ |

### Overall Status: [ ] All Pass [ ] Some Failures

---

## 🐛 Issues Found

| Test ID | Issue Description | Severity | Status |
|---------|------------------|----------|--------|
| | | | |
| | | | |
| | | | |

---

## ✅ Sign-Off

**Tested By:** _____________________

**Date:** _____________________

**Environment:** [ ] Development [ ] Staging [ ] Production

**Overall Assessment:** _____________________

---

## 📝 Notes

Additional observations or comments:

_____________________
_____________________
_____________________
