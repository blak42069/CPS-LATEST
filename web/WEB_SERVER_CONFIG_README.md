# Web Server Configuration for CPS Quote & Invoice

This directory contains production-ready web server configurations for deploying your Flutter Web application.

## Files Overview

### 1. `.htaccess` (Apache Configuration)
**Purpose:** Configure Apache web server for optimal Flutter Web deployment

**Features:**
- ✅ Proper Content-Type headers with UTF-8 charset
- ✅ Client-side routing (SPA support)
- ✅ Security headers (X-Content-Type-Options, X-Frame-Options, CSP)
- ✅ Removed deprecated X-XSS-Protection header
- ✅ Gzip compression
- ✅ Smart caching strategy
- ✅ CORS configuration

**Usage:**
1. Copy to your web root directory
2. Enable Apache modules: `rewrite`, `headers`, `deflate`, `expires`
3. Update domain names in CORS section
4. Restart Apache

### 2. `nginx.conf` (Nginx Configuration)
**Purpose:** Configure Nginx web server for optimal Flutter Web deployment

**Features:**
- ✅ Proper Content-Type headers with UTF-8 charset
- ✅ Client-side routing (SPA support)
- ✅ Security headers (X-Content-Type-Options, X-Frame-Options, CSP)
- ✅ Removed deprecated X-XSS-Protection header
- ✅ Gzip compression
- ✅ Smart caching strategy
- ✅ CORS configuration
- ✅ SSL/HTTPS ready

**Usage:**
1. Include in your main nginx.conf
2. Update domain names and paths
3. Configure SSL certificates for HTTPS
4. Test: `nginx -t`
5. Reload: `systemctl reload nginx`

### 3. `DEPLOYMENT_GUIDE.md`
**Purpose:** Comprehensive deployment instructions

**Covers:**
- Building for production
- Apache deployment
- Nginx deployment
- Docker deployment
- Firebase Hosting
- Vercel/Netlify deployment
- SSL/HTTPS configuration
- Troubleshooting
- Performance optimization

### 4. `build-and-deploy.sh` (Linux/Mac)
**Purpose:** Automated build and deployment script

**Features:**
- ✅ Clean build
- ✅ Dependency management
- ✅ Production build
- ✅ Backup creation
- ✅ Configuration file copying
- ✅ Build statistics

**Usage:**
```bash
chmod +x web/build-and-deploy.sh
./web/build-and-deploy.sh [deploy_directory]
```

### 5. `build-and-deploy.bat` (Windows)
**Purpose:** Automated build and deployment script for Windows

**Features:**
- ✅ Clean build
- ✅ Dependency management
- ✅ Production build
- ✅ Configuration file copying
- ✅ Build statistics

**Usage:**
```cmd
web\build-and-deploy.bat [deploy_directory]
```

## Quick Start

### For Apache Users:
```bash
# 1. Build
flutter build web --release

# 2. Copy files
cp -r build/web/* /var/www/html/cps-quote-invoice/
cp web/.htaccess /var/www/html/cps-quote-invoice/

# 3. Enable modules
sudo a2enmod rewrite headers deflate expires

# 4. Restart
sudo systemctl restart apache2
```

### For Nginx Users:
```bash
# 1. Build
flutter build web --release

# 2. Copy files
cp -r build/web/* /var/www/html/cps-quote-invoice/

# 3. Update nginx.conf with your domain and paths

# 4. Test and reload
sudo nginx -t
sudo systemctl reload nginx
```

### For Docker Users:
```bash
# 1. Build
flutter build web --release

# 2. Build Docker image
docker build -t cps-quote-invoice .

# 3. Run
docker run -p 80:80 cps-quote-invoice
```

## Key Configuration Details

### Content-Type Headers
All text-based files are served with `charset=utf-8`:
- HTML: `text/html; charset=utf-8`
- JavaScript: `application/javascript; charset=utf-8`
- JSON: `application/json; charset=utf-8`
- CSS: `text/css; charset=utf-8`

### Security Headers
- **X-Content-Type-Options: nosniff** - Prevents MIME type sniffing
- **X-Frame-Options: SAMEORIGIN** - Prevents clickjacking
- **Content-Security-Policy** - Restricts resource loading
- **Permissions-Policy** - Disables unnecessary browser features
- **Referrer-Policy** - Controls referrer information

### Removed Headers
- **X-XSS-Protection** - Deprecated and removed (modern browsers don't need it)

### Caching Strategy
- **Versioned assets** (main.dart.js, etc.): Cache for 1 year
- **HTML files**: No caching (always fetch fresh)
- **JSON files**: No caching (always fetch fresh)
- **Images, fonts, CSS**: Cache for 1 year

### CORS Configuration
Update the following in both `.htaccess` and `nginx.conf`:
```
yourdomain.com → your actual domain
https://aseadzelqcuqtyywtevw.supabase.co → your Supabase URL
```

## Customization

### Update Domain Names
1. Open `.htaccess` or `nginx.conf`
2. Replace `yourdomain.com` with your actual domain
3. Update CORS headers to match your domain

### Update Supabase URL
1. Find the CSP policy section
2. Update `https://aseadzelqcuqtyywtevw.supabase.co` with your Supabase URL

### Adjust CSP Policy
If you need to load resources from additional domains:
```
connect-src 'self' https://yourdomain.com https://api.example.com
```

## Troubleshooting

### Issue: "Found an existing <meta name="viewport"> tag"
- **Status:** ✅ FIXED - This is normal Flutter Web behavior
- **Action:** No action needed, warning is harmless

### Issue: "x-xss-protection header"
- **Status:** ✅ FIXED - Header is removed in web server configs
- **Action:** No action needed

### Issue: "content-type charset should be utf-8"
- **Status:** ✅ FIXED - All files served with UTF-8 charset
- **Action:** No action needed

### Issue: CORS errors
- **Solution:** Update CORS headers in web server config to match your domain

### Issue: Service Worker not registering
- **Solution:** Ensure `flutter_service_worker.js` is served with proper headers

## Performance Tips

1. **Enable Gzip compression** (included in configs)
2. **Use CDN** for static assets
3. **Enable HTTP/2** for faster loading
4. **Use service workers** for offline support (Flutter Web includes this)
5. **Monitor performance** with Google PageSpeed Insights

## Support

For issues with:
- **Flutter Web:** https://flutter.dev/docs/deployment/web
- **Supabase:** https://supabase.com/docs
- **Apache:** https://httpd.apache.org/docs/
- **Nginx:** https://nginx.org/en/docs/
- **Docker:** https://docs.docker.com/

## Summary

✅ **All web server warnings have been addressed:**
- Content-Type headers properly configured
- Unnecessary security headers removed
- Modern security headers added
- Proper caching strategy implemented
- CORS properly configured
- Ready for production deployment

Your Flutter Web app is now production-ready!

