# ⚠️ SCREEN DELETION SAFETY CHECKLIST
## Use this BEFORE deleting or modifying any screen

---

## STEP 1: IDENTIFY THE SCREEN

**Screen Name:** `_______________________`  
**File Path:** `lib/screens/_______________________`  
**Date:** `_______________________`

---

## STEP 2: CHECK IF SCREEN IS CRITICAL

### ⛔ NEVER DELETE THESE SCREENS:
- [ ] **modern_login_screen_new.dart** - Entry point (REQUIRED)
- [ ] **home_screen.dart** - Main hub (REQUIRED)
- [ ] **supabase_setup_screen.dart** - Initial setup (REQUIRED)
- [ ] **app_drawer.dart** (widget) - Global navigation (REQUIRED)
- [ ] **base_scaffold.dart** (widget) - Layout wrapper (REQUIRED)

**If checked above, STOP - DO NOT DELETE**

---

## STEP 3: SEARCH FOR REFERENCES

### A. Search for Screen Name in Codebase:
```bash
grep -r "ScreenName" lib/
```
**Results:** `_______________________`

### B. Search for Navigation Calls:
```bash
grep -r "Navigator.*ScreenName" lib/
```
**Results:** `_______________________`

### C. Search for Import Statements:
```bash
grep -r "import.*screen_name" lib/
```
**Results:** `_______________________`

### D. Check Specific Files:
- [ ] **lib/widgets/app_drawer.dart** - Check drawer menu items
- [ ] **lib/screens/home_screen.dart** - Check home screen cards
- [ ] **lib/main.dart** - Check initial screen setup
- [ ] **lib/screens/quotes_screen.dart** - If quote-related
- [ ] **lib/screens/clients_screen.dart** - If client-related
- [ ] **lib/screens/admin_screen.dart** - If admin-related

**Found References:** `_______________________`

---

## STEP 4: CHECK NAVIGATION FLOWS

### Navigation Paths Found:
- [ ] Home Screen → This Screen
- [ ] Drawer Menu → This Screen
- [ ] Another Screen → This Screen
- [ ] FAB Button → This Screen
- [ ] Card Tap → This Screen
- [ ] AppBar Action → This Screen

**List all navigation paths:**
```
1. _______________________
2. _______________________
3. _______________________
```

---

## STEP 5: CHECK PERMISSIONS

- [ ] Does this screen require specific permissions?
- [ ] Is it listed in app_drawer.dart with permission checks?
- [ ] Will removing it break permission system?
- [ ] Are there permission-based buttons that navigate here?

**Permission Required:** `_______________________`

---

## STEP 6: CHECK DEPENDENCIES

### Service Dependencies:
- [ ] Does this screen use unique services?
- [ ] Are service methods only used by this screen?
- [ ] Will removing break service functionality?

**Services Used:** `_______________________`

### Widget Dependencies:
- [ ] Does this screen export widgets used elsewhere?
- [ ] Are there custom widgets specific to this screen?
- [ ] Will removing break other screens?

**Widgets Used:** `_______________________`

### Data Dependencies:
- [ ] Is this screen part of critical data flow?
- [ ] Do other screens depend on this screen's output?
- [ ] Will removing break user workflows?

---

## STEP 7: CHECK ALTERNATIVES

- [ ] Does functionality exist in other screens?
- [ ] Is this a duplicate screen?
- [ ] Is this a legacy screen (like create_quote_screen.dart)?
- [ ] Can functionality be merged into another screen?

**Alternative Screens:** `_______________________`

---

## STEP 8: IMPACT ASSESSMENT

### What Will Break:
- [ ] Navigation paths
- [ ] User workflows
- [ ] Permission system
- [ ] Service functionality
- [ ] Other screens

**Impact Level:** `[ ] Low  [ ] Medium  [ ] High  [ ] Critical`

---

## STEP 9: MIGRATION PLAN (if needed)

### If screen is being replaced:
- [ ] New screen identified: `_______________________`
- [ ] All navigation paths updated
- [ ] All imports updated
- [ ] All references updated
- [ ] Drawer menu updated
- [ ] Home screen cards updated

---

## STEP 10: FINAL VERIFICATION

### Before Deletion:
- [ ] All references found and documented
- [ ] All navigation paths identified
- [ ] All dependencies checked
- [ ] Impact assessed
- [ ] Migration plan created (if needed)
- [ ] Backup created
- [ ] Team notified (if applicable)

### After Deletion:
- [ ] Code compiles without errors
- [ ] Navigation tested
- [ ] No broken imports
- [ ] No broken references
- [ ] Drawer menu still works
- [ ] Home screen still works
- [ ] Related screens still work

---

## DECISION

**Can this screen be safely deleted?**
- [ ] ✅ YES - Safe to delete
- [ ] ⚠️ YES - But requires migration/updates
- [ ] ❌ NO - Too many dependencies
- [ ] ❌ NO - Critical screen

**Reason:** `_______________________`

**Approved By:** `_______________________`  
**Date:** `_______________________`

---

## NOTES

```
_______________________________________________________________________
_______________________________________________________________________
_______________________________________________________________________
_______________________________________________________________________
```

---

## QUICK REFERENCE

### Critical Screens (Never Delete):
1. modern_login_screen_new.dart
2. home_screen.dart
3. supabase_setup_screen.dart
4. app_drawer.dart (widget)
5. base_scaffold.dart (widget)

### Always Check:
- app_drawer.dart for menu items
- home_screen.dart for cards
- All screens for Navigator.push calls
- All files for import statements

### Search Commands:
```bash
# Find all references
grep -r "ScreenName" lib/

# Find navigation calls
grep -r "Navigator.*ScreenName" lib/

# Find imports
grep -r "import.*screen_name" lib/
```






