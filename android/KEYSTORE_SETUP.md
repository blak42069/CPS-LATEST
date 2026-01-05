# Android Release Keystore Setup Guide

This guide will help you set up a release keystore for signing your Android app for production.

## Step 1: Generate the Keystore

### On Windows:
Run the batch script:
```bash
cd android
generate-keystore.bat
```

### On Linux/Mac:
Run the shell script:
```bash
cd android
chmod +x generate-keystore.sh
./generate-keystore.sh
```

### Manual Method:
If you prefer to run the command manually:
```bash
cd android
keytool -genkey -v -keystore keystore/upload-keystore.jks -keyalg RSA -keysize 2048 -validity 10000 -alias upload
```

**Important:** During keystore generation, you will be prompted for:
- **Keystore password**: Choose a strong password and remember it!
- **Key password**: You can use the same password or a different one
- **Your name**: Your full name
- **Organizational unit**: Your department (optional)
- **Organization**: Canyon Protection Services (Pty) Ltd.
- **City/Locality**: Your city
- **State/Province**: Your state/province
- **Country code**: ZA (for South Africa) or your country code

## Step 2: Create key.properties File

1. Copy the example file:
   ```bash
   cd android
   copy key.properties.example key.properties
   ```
   (On Linux/Mac: `cp key.properties.example key.properties`)

2. Edit `key.properties` and fill in your actual values:
   ```properties
   storeFile=keystore/upload-keystore.jks
   storePassword=YOUR_KEYSTORE_PASSWORD_HERE
   keyAlias=upload
   keyPassword=YOUR_KEY_PASSWORD_HERE
   ```

   Replace:
   - `YOUR_KEYSTORE_PASSWORD_HERE` with the keystore password you entered in Step 1
   - `YOUR_KEY_PASSWORD_HERE` with the key password you entered in Step 1

## Step 3: Verify Setup

After completing the above steps, your `android/` directory should have:
- ✅ `keystore/upload-keystore.jks` - Your keystore file
- ✅ `key.properties` - Your keystore configuration (with real passwords)

## Security Notes

⚠️ **CRITICAL SECURITY WARNINGS:**

1. **Never commit these files to version control:**
   - `key.properties` (already in `.gitignore`)
   - `keystore/*.jks` (already in `.gitignore`)
   - `keystore/*.keystore` (already in `.gitignore`)

2. **Backup your keystore:**
   - Store `upload-keystore.jks` in a secure location
   - Keep a record of your passwords in a secure password manager
   - **If you lose the keystore or forget the password, you cannot update your app on Google Play Store!**

3. **Keep passwords secure:**
   - Use strong, unique passwords
   - Don't share the keystore or passwords
   - Consider using a password manager

## Testing the Setup

To verify your keystore is configured correctly, try building a release APK:

```bash
flutter build apk --release
```

If the build succeeds, your keystore is properly configured!

## Troubleshooting

### "keytool: command not found"
- Make sure Java JDK is installed
- Add Java's `bin` directory to your PATH
- On Windows, Java is usually at: `C:\Program Files\Java\jdk-XX\bin`

### "Keystore was tampered with, or password was incorrect"
- Double-check your passwords in `key.properties`
- Make sure there are no extra spaces or quotes

### Build still uses debug signing
- Verify `key.properties` exists in the `android/` directory
- Check that the keystore file path in `key.properties` is correct
- Ensure the keystore file actually exists at that path

## Need Help?

If you encounter issues:
1. Check that all paths in `key.properties` are correct
2. Verify the keystore file exists
3. Ensure passwords match what you entered during keystore creation
4. Review the build output for specific error messages

