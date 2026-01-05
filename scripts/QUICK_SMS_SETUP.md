# Quick SMS Setup for Android Emulator

## ✅ Easiest Method (No Installation Required)

### Step 1: Start Your Emulator
```powershell
flutter emulators --launch galaxy_s25_ultra
```

Wait for the emulator to fully boot (about 30 seconds).

### Step 2: Open Extended Controls

**Option A: Click the button**
- Look for the **...** (three dots) button on the right side of the emulator window
- Click it to open Extended Controls

**Option B: Keyboard shortcut**
- Press `Ctrl + Shift + A` while the emulator window is focused

### Step 3: Configure Phone Number

1. In Extended Controls, click **Phone** in the left sidebar
2. In the "Phone number" field, enter: `+15551234567` (or any number you prefer)
3. Click **Set** button
4. Your emulator now has this phone number!

### Step 4: Send Test SMS

1. Still in the **Phone** tab
2. In "From number" field, enter: `+15559876543` (or any sender number)
3. In "SMS message" field, enter your message (e.g., "Your code is 123456")
4. Click **Send Message**
5. The SMS will appear in the emulator's Messages app!

## 📱 Viewing SMS on Emulator

1. Open the **Messages** app on the emulator
2. You should see the SMS you just sent
3. Your Flutter app can read these SMS messages if you implement SMS reading

## 🔄 Quick Test

To quickly test SMS reception:
1. Open Extended Controls (`...` button)
2. Go to **Phone** tab
3. Send yourself a test SMS with a verification code
4. Check Messages app to confirm it arrived

## 💡 Tips

- **Phone Number Format**: Use international format with `+` (e.g., `+15551234567`)
- **Multiple SMS**: You can send multiple test SMS by repeating Step 4
- **Different Senders**: Change the "From number" to simulate different senders
- **Verification Codes**: Use this to test SMS verification features in your app

## 🚀 Next Steps

Once SMS is working:
- Test SMS reading in your Flutter app
- Implement SMS verification if needed
- Configure Twilio for production SMS (already integrated in your app)






















