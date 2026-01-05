#!/bin/bash

# CPS Quote & Invoice - Build and Deploy Script
# This script builds the Flutter Web app and prepares it for deployment

set -e  # Exit on error

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

# Configuration
BUILD_DIR="build/web"
DEPLOY_DIR="${1:-.}"
TIMESTAMP=$(date +%Y%m%d_%H%M%S)
BACKUP_DIR="backups/backup_$TIMESTAMP"

echo -e "${YELLOW}=== CPS Quote & Invoice - Build and Deploy ===${NC}"

# Step 1: Clean previous build
echo -e "${YELLOW}Step 1: Cleaning previous build...${NC}"
flutter clean
rm -rf $BUILD_DIR

# Step 2: Get dependencies
echo -e "${YELLOW}Step 2: Getting dependencies...${NC}"
flutter pub get

# Step 3: Build for web
echo -e "${YELLOW}Step 3: Building for web (release mode)...${NC}"
flutter build web --release

# Step 4: Verify build
echo -e "${YELLOW}Step 4: Verifying build...${NC}"
if [ ! -d "$BUILD_DIR" ]; then
    echo -e "${RED}Build failed! Directory $BUILD_DIR not found.${NC}"
    exit 1
fi

if [ ! -f "$BUILD_DIR/index.html" ]; then
    echo -e "${RED}Build failed! index.html not found.${NC}"
    exit 1
fi

echo -e "${GREEN}Build successful!${NC}"

# Step 5: Create backup (if deploying to existing directory)
if [ -d "$DEPLOY_DIR/index.html" ]; then
    echo -e "${YELLOW}Step 5: Creating backup...${NC}"
    mkdir -p $BACKUP_DIR
    cp -r $DEPLOY_DIR/* $BACKUP_DIR/
    echo -e "${GREEN}Backup created at: $BACKUP_DIR${NC}"
fi

# Step 6: Copy web server configs
echo -e "${YELLOW}Step 6: Copying web server configurations...${NC}"
cp web/.htaccess $BUILD_DIR/
cp web/nginx.conf $BUILD_DIR/

# Step 7: Generate build info
echo -e "${YELLOW}Step 7: Generating build information...${NC}"
cat > $BUILD_DIR/BUILD_INFO.txt << EOF
Build Information
=================
Build Date: $(date)
Flutter Version: $(flutter --version | head -1)
Build Mode: Release
Build Directory: $BUILD_DIR

Files Included:
- index.html (Flutter Web entry point)
- main.dart.js (Compiled Dart code)
- flutter_service_worker.js (Service worker for PWA)
- manifest.json (PWA manifest)
- .htaccess (Apache configuration)
- nginx.conf (Nginx configuration)

Deployment Instructions:
1. Copy all files from $BUILD_DIR to your web server
2. For Apache: Ensure .htaccess is in the root directory
3. For Nginx: Include nginx.conf in your server configuration
4. Update domain names in web server configs
5. Enable HTTPS with SSL certificate
6. Test at: https://yourdomain.com

For detailed instructions, see: DEPLOYMENT_GUIDE.md
EOF

# Step 8: Display build statistics
echo -e "${YELLOW}Step 8: Build Statistics${NC}"
echo "Build directory size: $(du -sh $BUILD_DIR | cut -f1)"
echo "Number of files: $(find $BUILD_DIR -type f | wc -l)"
echo ""
echo "Main files:"
ls -lh $BUILD_DIR/main.dart.js 2>/dev/null || echo "  main.dart.js: Not found"
ls -lh $BUILD_DIR/flutter_service_worker.js 2>/dev/null || echo "  flutter_service_worker.js: Not found"
ls -lh $BUILD_DIR/index.html 2>/dev/null || echo "  index.html: Not found"

# Step 9: Summary
echo ""
echo -e "${GREEN}=== Build Complete ===${NC}"
echo ""
echo "Build output directory: $BUILD_DIR"
echo ""
echo "Next steps:"
echo "1. Review the build output in: $BUILD_DIR"
echo "2. Test locally: flutter run -d chrome"
echo "3. Deploy to your web server"
echo "4. Update domain names in .htaccess and nginx.conf"
echo "5. Enable HTTPS with SSL certificate"
echo ""
echo "For detailed deployment instructions, see: web/DEPLOYMENT_GUIDE.md"
echo ""

# Optional: Copy to deploy directory if specified
if [ "$DEPLOY_DIR" != "." ]; then
    echo -e "${YELLOW}Copying to deploy directory: $DEPLOY_DIR${NC}"
    mkdir -p $DEPLOY_DIR
    cp -r $BUILD_DIR/* $DEPLOY_DIR/
    echo -e "${GREEN}Files copied successfully!${NC}"
fi

echo -e "${GREEN}Done!${NC}"

