#!/usr/bin/env bash
# Instancia EC2 "frontend": React (Vite) compilado y servido por nginx en el puerto 80.
# Uso: sudo VITE_API_URL=http://<IP pública del gateway> ./04-frontend.sh
set -euo pipefail
: "${VITE_API_URL:?Falta VITE_API_URL (URL pública del gateway, sin / final)}"
REPO="${FRONTEND_REPO:-https://github.com/Matiasdyv/EvaluacionParcial2-Fullstack-II.git}"

apt-get update -y
DEBIAN_FRONTEND=noninteractive apt-get install -y nginx git curl
curl -fsSL https://deb.nodesource.com/setup_22.x | bash -
DEBIAN_FRONTEND=noninteractive apt-get install -y nodejs

rm -rf /opt/frontend-src && git clone "$REPO" /opt/frontend-src
cd /opt/frontend-src
npm ci
VITE_API_URL="$VITE_API_URL" npm run build   # la URL queda fijada en el build

rm -rf /var/www/saludtotal && mkdir -p /var/www/saludtotal && cp -r dist/* /var/www/saludtotal/
cat > /etc/nginx/sites-available/default <<'NGINX'
server {
    listen 80 default_server;
    root /var/www/saludtotal;
    index index.html;
    # La app usa BrowserRouter: cualquier ruta debe devolver index.html
    location / { try_files $uri /index.html; }
}
NGINX
nginx -t && systemctl enable nginx && systemctl restart nginx
echo "OK: frontend publicado. Abre http://<IP pública de esta instancia>"
