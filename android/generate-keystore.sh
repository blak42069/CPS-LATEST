#!/bin/bash
# Script to generate a release keystore for Android app signing
# This will prompt you for keystore information

echo "========================================"
echo "Android Release Keystore Generator"
echo "========================================"
echo ""
echo "This script will generate a keystore file for signing your release builds."
echo "You will be prompted to enter:"
echo "  - A password for the keystore"
echo "  - Your name and organizational information"
echo "  - A password for the key alias"
echo ""
echo "IMPORTANT: Remember these passwords - you'll need them for future builds!"
echo ""

# Create keystore directory if it doesn't exist
mkdir -p keystore

# Generate the keystore
keytool -genkey -v -keystore keystore/upload-keystore.jks -keyalg RSA -keysize 2048 -validity 10000 -alias upload

if [ $? -eq 0 ]; then
    echo ""
    echo "========================================"
    echo "Keystore generated successfully!"
    echo "========================================"
    echo ""
    echo "Next steps:"
    echo "1. Copy key.properties.example to key.properties:"
    echo "   cp key.properties.example key.properties"
    echo ""
    echo "2. Edit key.properties and fill in:"
    echo "   - storePassword: The keystore password you just entered"
    echo "   - keyPassword: The key password you just entered"
    echo "   - keyAlias: Should be 'upload' (already set)"
    echo "   - storeFile: Should be 'keystore/upload-keystore.jks' (already set)"
    echo ""
else
    echo ""
    echo "========================================"
    echo "ERROR: Keystore generation failed!"
    echo "========================================"
    echo ""
    echo "Make sure you have Java JDK installed and keytool is in your PATH."
fi

