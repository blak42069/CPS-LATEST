# Android Emulator SMS Setup Guide

This guide explains how to set up SMS simulation for Android emulators. **Note:** Android emulators cannot receive real SMS messages, but you can simulate SMS for testing purposes.

## ⚡ Quick Setup (Easiest Method - No ADB Required)

### Using Android Studio Extended Controls (Recommended)

1. **Start your emulator:**
   ```powershell
   flutter emulators --launch galaxy_s25_ultra
   ```

2. **Open Extended Controls:**
   - In the emulator window, click the **...** (three dots) button on the right sidebar
   - Or press `Ctrl + Shift + A` (Windows)

3. **Set Phone Number:**
   - Click on **Phone** in the left menu
   - Enter a phone number (e.g., `+15551234567`)
   - Click **Set**

4. **Send Test SMS:**
   - In the same **Phone** tab
   - Enter a sender number (e.g., `+15559876543`)
   - Enter your message (e.g., "Your verification code is 123456")
   - Click **Send Message**
   - The SMS will appear in the emulator's Messages app

## Alternative: Using Scripts (Requires ADB)

If you have Android SDK Platform Tools installed:

1. **Start your emulator:**
   ```powershell
   flutter emulators --launch galaxy_s25_ultra
   ```

2. **Run the setup script:**
   ```powershell
   .\scripts\setup_emulator_sms.ps1
   ```

3. **Send a test SMS:**
   ```powershell
   .\scripts\send_test_sms.ps1 -Message "Your verification code is 123456"
   ```

## Manual Setup

### Method 1: Using ADB Commands

1. **Find your ADB path** (usually in Android SDK):
   ```
   %LOCALAPPDATA%\Android\Sdk\platform-tools\adb.exe
   ```

2. **Set a phone number for the emulator:**
   ```powershell
   adb shell "service call iphonesubinfo 1 s16 +15551234567"
   ```

3. **Send a test SMS:**
   ```powershell
   adb emu sms send +15559876543 "Your verification code is 123456"
   ```

### Method 2: Using Android Studio Extended Controls

1. Open Android Studio
2. Click the **...** (three dots) button in the emulator toolbar
3. Go to **Phone** tab
4. Enter a phone number (e.g., `+15551234567`)
5. Click **Send SMS** to simulate receiving an SMS

## Using SMS in Your App

### Testing SMS Verification

If you're implementing SMS verification in your app:

1. **Set up the emulator phone number** using the setup script
2. **Send test SMS** with verification codes:
   ```powershell
   .\scripts\send_test_sms.ps1 -Message "Your CPS Smart Central code is: 123456"
   ```
3. **Check the Messages app** on the emulator to see the SMS
4. **Your app can read SMS** using the `sms_autofill` or `sms_advanced` package

### Recommended Flutter Packages for SMS

- **`sms_autofill`**: Automatically reads SMS verification codes
- **`sms_advanced`**: Advanced SMS reading and sending capabilities
- **`permission_handler`**: Request SMS permissions

### Example: Reading SMS in Flutter

```dart
import 'package:sms_autofill/sms_autofill.dart';

// Request phone number hint
final SmsAutoFill _autoFill = SmsAutoFill();
final phoneNumber = await _autoFill.getHint();

// Listen for SMS
await _autoFill.listenForCode();
```

## Limitations

⚠️ **Important Notes:**

1. **No Real SMS**: Emulators cannot receive real SMS from actual phone numbers
2. **Simulation Only**: All SMS must be sent via ADB or Android Studio
3. **Testing Only**: This setup is for development/testing only
4. **Production**: For production SMS, use services like Twilio (already integrated in your app)

## Troubleshooting

### ADB Not Found
- Install Android SDK Platform Tools
- Add to PATH: `%LOCALAPPDATA%\Android\Sdk\platform-tools`

### Emulator Not Detected
- Make sure emulator is running: `flutter devices`
- Wait 30 seconds after emulator starts before running scripts

### SMS Not Appearing
- Check Messages app on emulator
- Try alternative method: `adb shell "am start -a android.intent.action.SENDTO -d sms:+15551234567"`

## Integration with Twilio

Your app already has Twilio integration configured. For production SMS:

1. Configure Twilio in Integration Settings
2. Use the Twilio service to send real SMS
3. For testing, use the emulator SMS simulation scripts

## Next Steps

- [ ] Run `setup_emulator_sms.ps1` to configure phone number
- [ ] Test SMS reception with `send_test_sms.ps1`
- [ ] Integrate SMS reading in your Flutter app if needed
- [ ] Configure Twilio for production SMS sending

