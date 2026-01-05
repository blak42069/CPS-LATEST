# CPS Quote & Invoice - Web Deployment Guide

This guide explains how to deploy your Flutter Web application with proper web server configuration.

## Files Included

1. **`.htaccess`** - Apache web server configuration
2. **`nginx.conf`** - Nginx web server configuration
3. **`index.html`** - Flutter Web entry point (already configured)
4. **`manifest.json`** - PWA manifest (already configured)

## Building for Production

```bash
flutter build web --release
```

This creates an optimized build in `build/web/` directory.

## Deployment Options

### Option 1: Apache Web Server

1. **Copy files to your web server:**
   ```bash
   cp -r build/web/* /var/www/html/cps-quote-invoice/
   cp web/.htaccess /var/www/html/cps-quote-invoice/
   ```

2. **Enable required Apache modules:**
   ```bash
   sudo a2enmod rewrite
   sudo a2enmod headers
   sudo a2enmod deflate
   sudo a2enmod expires
   ```

3. **Restart Apache:**
   ```bash
   sudo systemctl restart apache2
   ```

4. **Update `.htaccess` if needed:**
   - Change CORS headers to match your domain
   - Adjust CSP policy as needed

### Option 2: Nginx Web Server

1. **Copy files to your web server:**
   ```bash
   cp -r build/web/* /var/www/html/cps-quote-invoice/
   ```

2. **Update `nginx.conf`:**
   - Replace `yourdomain.com` with your actual domain
   - Replace `/path/to/build/web` with actual path
   - Update SSL certificate paths for HTTPS

3. **Include in main nginx.conf:**
   ```nginx
   include /path/to/web/nginx.conf;
   ```

4. **Test and reload Nginx:**
   ```bash
   sudo nginx -t
   sudo systemctl reload nginx
   ```

### Option 3: Docker Deployment

Create a `Dockerfile`:

```dockerfile
FROM nginx:alpine
COPY build/web /usr/share/nginx/html
COPY web/nginx.conf /etc/nginx/conf.d/default.conf
EXPOSE 80
CMD ["nginx", "-g", "daemon off;"]
```

Build and run:
```bash
docker build -t cps-quote-invoice .
docker run -p 80:80 cps-quote-invoice
```

### Option 4: Firebase Hosting

1. **Install Firebase CLI:**
   ```bash
   npm install -g firebase-tools
   ```

2. **Initialize Firebase:**
   ```bash
   firebase init hosting
   ```

3. **Deploy:**
   ```bash
   flutter build web --release
   firebase deploy
   ```

### Option 5: Vercel or Netlify

1. **Connect your Git repository**
2. **Set build command:** `flutter build web --release`
3. **Set publish directory:** `build/web`
4. **Deploy automatically on push**

## Configuration Details

### Content-Type Headers
- HTML files: `text/html; charset=utf-8`
- JavaScript: `application/javascript; charset=utf-8`
- JSON: `application/json; charset=utf-8`
- WebAssembly: `application/wasm`

### Security Headers
- **X-Content-Type-Options:** Prevents MIME type sniffing
- **X-Frame-Options:** Prevents clickjacking
- **Content-Security-Policy:** Restricts resource loading
- **Permissions-Policy:** Disables unnecessary browser features
- **Referrer-Policy:** Controls referrer information

### Caching Strategy
- **Versioned assets** (main.dart.js, etc.): Cache for 1 year
- **HTML files:** No caching (always fetch fresh)
- **JSON files:** No caching (always fetch fresh)

### CORS Configuration
Update the CORS headers in both `.htaccess` and `nginx.conf` to match your domain:

```
Access-Control-Allow-Origin: https://yourdomain.com
```

## SSL/HTTPS Configuration

For production, always use HTTPS:

### Let's Encrypt (Free SSL)

```bash
sudo apt-get install certbot python3-certbot-apache
sudo certbot certonly --apache -d yourdomain.com -d www.yourdomain.com
```

Then update your web server configuration with the certificate paths.

## Troubleshooting

### Issue: "Found an existing <meta name="viewport"> tag"
- **Solution:** This is normal Flutter Web behavior. The warning is harmless.

### Issue: CORS errors when calling Supabase
- **Solution:** Update the CSP policy in your web server config to include Supabase domain:
  ```
  connect-src 'self' https://aseadzelqcuqtyywtevw.supabase.co
  ```

### Issue: Service Worker not registering
- **Solution:** Ensure your web server serves `flutter_service_worker.js` with proper headers

### Issue: Images not loading
- **Solution:** Check CORS headers and CSP policy for image sources

## Performance Optimization

1. **Enable Gzip compression** (both Apache and Nginx configs include this)
2. **Use CDN** for static assets
3. **Enable HTTP/2** for faster loading
4. **Minify assets** (Flutter build does this automatically)
5. **Use service workers** for offline support (Flutter Web includes this)

## Monitoring

Monitor these metrics:
- Page load time
- Time to interactive (TTI)
- Cumulative layout shift (CLS)
- First contentful paint (FCP)

Use tools like:
- Google PageSpeed Insights
- WebPageTest
- Lighthouse (built into Chrome DevTools)

## Support

For issues with:
- **Flutter Web:** https://flutter.dev/docs/deployment/web
- **Supabase:** https://supabase.com/docs
- **Web Server:** Consult your hosting provider's documentation

