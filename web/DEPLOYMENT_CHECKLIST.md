# CPS Quote & Invoice - Deployment Checklist

Use this checklist to ensure your Flutter Web app is properly deployed and configured.

## Pre-Deployment

- [ ] **Code Review**
  - [ ] All features tested locally
  - [ ] No console errors in browser DevTools
  - [ ] No unhandled exceptions
  - [ ] All API endpoints working

- [ ] **Build Verification**
  - [ ] Run `flutter build web --release`
  - [ ] Build completes without errors
  - [ ] `build/web/` directory created
  - [ ] `index.html` exists in build directory
  - [ ] `main.dart.js` exists in build directory

- [ ] **Configuration Review**
  - [ ] Supabase URL correct in code
  - [ ] API keys not exposed in client code
  - [ ] Environment variables properly set
  - [ ] Logging configured for production

## Web Server Configuration

### Apache Deployment

- [ ] **Files Copied**
  - [ ] All files from `build/web/` copied to web root
  - [ ] `.htaccess` copied to web root
  - [ ] Permissions set correctly (644 for files, 755 for directories)

- [ ] **Apache Modules Enabled**
  - [ ] `mod_rewrite` enabled
  - [ ] `mod_headers` enabled
  - [ ] `mod_deflate` enabled
  - [ ] `mod_expires` enabled

- [ ] **Configuration Updated**
  - [ ] Domain names updated in `.htaccess`
  - [ ] CORS headers updated for your domain
  - [ ] CSP policy reviewed and updated
  - [ ] Supabase URL in CSP policy correct

- [ ] **Testing**
  - [ ] Apache restarted: `sudo systemctl restart apache2`
  - [ ] No Apache errors: `sudo apache2ctl configtest`
  - [ ] Website loads at `http://yourdomain.com`
  - [ ] Client-side routing works (refresh on any page)

### Nginx Deployment

- [ ] **Files Copied**
  - [ ] All files from `build/web/` copied to web root
  - [ ] `nginx.conf` reviewed and included in main config

- [ ] **Configuration Updated**
  - [ ] Domain names updated in `nginx.conf`
  - [ ] Web root path correct
  - [ ] CORS headers updated for your domain
  - [ ] CSP policy reviewed and updated
  - [ ] Supabase URL in CSP policy correct

- [ ] **Testing**
  - [ ] Nginx config valid: `sudo nginx -t`
  - [ ] Nginx reloaded: `sudo systemctl reload nginx`
  - [ ] Website loads at `http://yourdomain.com`
  - [ ] Client-side routing works (refresh on any page)

## HTTPS/SSL Configuration

- [ ] **SSL Certificate Obtained**
  - [ ] Certificate from Let's Encrypt or other CA
  - [ ] Certificate file location noted
  - [ ] Private key file location noted
  - [ ] Certificate not expired

- [ ] **Web Server Updated**
  - [ ] Apache: SSL module enabled (`a2enmod ssl`)
  - [ ] Nginx: SSL configuration added
  - [ ] Certificate paths correct in config
  - [ ] HTTP redirects to HTTPS

- [ ] **Testing**
  - [ ] Website loads at `https://yourdomain.com`
  - [ ] No SSL warnings in browser
  - [ ] SSL certificate valid (check in browser)
  - [ ] HTTP requests redirect to HTTPS

## Headers Verification

- [ ] **Content-Type Headers**
  - [ ] HTML served as `text/html; charset=utf-8`
  - [ ] JavaScript served as `application/javascript; charset=utf-8`
  - [ ] JSON served as `application/json; charset=utf-8`
  - [ ] WebAssembly served as `application/wasm`

- [ ] **Security Headers Present**
  - [ ] `X-Content-Type-Options: nosniff`
  - [ ] `X-Frame-Options: SAMEORIGIN`
  - [ ] `Content-Security-Policy` present
  - [ ] `Permissions-Policy` present
  - [ ] `Referrer-Policy` present

- [ ] **Deprecated Headers Removed**
  - [ ] `X-XSS-Protection` not present
  - [ ] No unnecessary headers added

**Check headers with:**
```bash
curl -I https://yourdomain.com
```

## Functionality Testing

- [ ] **Basic Navigation**
  - [ ] Login page loads
  - [ ] Can enter name and PIN
  - [ ] Login button works
  - [ ] Dashboard loads after login

- [ ] **API Connectivity**
  - [ ] Supabase connection works
  - [ ] Can fetch data from database
  - [ ] Can insert/update data
  - [ ] Error handling works

- [ ] **PWA Features**
  - [ ] Service worker registered (check DevTools)
  - [ ] App can be installed (PWA prompt appears)
  - [ ] Works offline (after caching)
  - [ ] Manifest.json loads correctly

- [ ] **Performance**
  - [ ] Page loads in < 3 seconds
  - [ ] No console errors
  - [ ] No network errors
  - [ ] Images load correctly

## Browser Compatibility

- [ ] **Chrome/Edge**
  - [ ] App loads and functions
  - [ ] No console errors
  - [ ] PWA features work

- [ ] **Firefox**
  - [ ] App loads and functions
  - [ ] No console errors

- [ ] **Safari**
  - [ ] App loads and functions
  - [ ] No console errors

- [ ] **Mobile Browsers**
  - [ ] Responsive design works
  - [ ] Touch input works
  - [ ] Keyboard input works

## Performance Optimization

- [ ] **Caching Verified**
  - [ ] Static assets cached for 1 year
  - [ ] HTML not cached
  - [ ] JSON not cached
  - [ ] Service worker caching works

- [ ] **Compression Enabled**
  - [ ] Gzip compression active
  - [ ] Response sizes reduced
  - [ ] No uncompressed large files

- [ ] **CDN Configured** (if applicable)
  - [ ] Static assets served from CDN
  - [ ] CDN cache headers correct
  - [ ] CDN purge working

## Monitoring & Logging

- [ ] **Error Monitoring**
  - [ ] Error tracking service configured (Sentry, etc.)
  - [ ] Errors being logged
  - [ ] Alerts configured

- [ ] **Performance Monitoring**
  - [ ] Analytics configured (Google Analytics, etc.)
  - [ ] Page load times tracked
  - [ ] User interactions tracked

- [ ] **Server Logs**
  - [ ] Web server logs accessible
  - [ ] Error logs reviewed
  - [ ] Access logs reviewed

## Post-Deployment

- [ ] **Announce Deployment**
  - [ ] Users notified of new version
  - [ ] Release notes published
  - [ ] Support team informed

- [ ] **Monitor for Issues**
  - [ ] Check error logs daily for first week
  - [ ] Monitor performance metrics
  - [ ] Respond to user feedback

- [ ] **Backup & Recovery**
  - [ ] Backup of deployed files created
  - [ ] Backup location documented
  - [ ] Recovery procedure tested

- [ ] **Documentation Updated**
  - [ ] Deployment documentation updated
  - [ ] Configuration documented
  - [ ] Known issues documented

## Rollback Plan

- [ ] **Rollback Procedure Documented**
  - [ ] Previous version backed up
  - [ ] Rollback steps written down
  - [ ] Rollback tested (if possible)

- [ ] **Emergency Contacts**
  - [ ] Support team contact info available
  - [ ] Escalation procedure documented
  - [ ] On-call schedule established

## Sign-Off

- [ ] **Deployment Approved**
  - [ ] Project manager approval
  - [ ] QA approval
  - [ ] Security review completed

- [ ] **Deployment Completed**
  - [ ] All checklist items completed
  - [ ] No critical issues remaining
  - [ ] Ready for production use

---

**Deployment Date:** _______________

**Deployed By:** _______________

**Approved By:** _______________

**Notes:**
```
_________________________________________________________________

_________________________________________________________________

_________________________________________________________________
```

---

## Quick Reference

### Check Headers
```bash
curl -I https://yourdomain.com
```

### Check SSL Certificate
```bash
openssl s_client -connect yourdomain.com:443
```

### Check Gzip Compression
```bash
curl -I -H "Accept-Encoding: gzip" https://yourdomain.com
```

### View Apache Logs
```bash
sudo tail -f /var/log/apache2/error.log
sudo tail -f /var/log/apache2/access.log
```

### View Nginx Logs
```bash
sudo tail -f /var/log/nginx/error.log
sudo tail -f /var/log/nginx/access.log
```

### Test Nginx Config
```bash
sudo nginx -t
```

### Reload Web Server
```bash
# Apache
sudo systemctl reload apache2

# Nginx
sudo systemctl reload nginx
```

