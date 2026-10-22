#!/usr/bin/env bash
# Se ejecuta EN el servidor (Ubuntu) como root, después de subir los archivos a /tmp/motostith-subida.
# Instala el servicio del juego (UDP 24680) y la página de descargas (HTTPS por Traefik).
set -euo pipefail
SRC=/tmp/motostith-subida

id -u motostith >/dev/null 2>&1 || useradd --system --home /opt/motostith --shell /usr/sbin/nologin motostith
mkdir -p /opt/motostith /var/www/motostith/downloads

install -o motostith -g motostith -m 755 "$SRC/motostith_server.x86_64" /opt/motostith/motostith_server.x86_64
install -m 644 "$SRC/motostith-server.service" /etc/systemd/system/motostith-server.service
systemctl daemon-reload
systemctl enable motostith-server >/dev/null
systemctl restart motostith-server

# Firewall: solo si ufw está activo.
if command -v ufw >/dev/null && ufw status | grep -q "Status: active"; then
  ufw allow 24680/udp >/dev/null
fi

# Página de descargas: nginx en un contenedor Docker publicado por el Traefik de Coolify con HTTPS
# (Let's Encrypt) en DOMINIO.
# No se instala nginx en el sistema porque chocaría con Traefik en los puertos 80 y 443.
DOMINIO=motostith.newonline.digital
cp -r "$SRC/web/." /var/www/motostith/
install -m 644 "$SRC/nginx-motostith.conf" /var/www/motostith.conf
find /var/www/motostith -name "*.import" -delete
# Precomprime el juego web una sola vez (el .wasm baja de ~38 MB a ~10 MB y el .pck de ~6 MB a ~6 MB).
find /var/www/motostith/jugar -type f \( -name "*.wasm" -o -name "*.js" -o -name "*.pck" \) -exec gzip -9 -kf {} +
chmod -R a+rX /var/www/motostith   # scp desde Windows deja carpetas en 700 y nginx no podría leerlas
docker rm -f motostith-web >/dev/null 2>&1 || true
docker run -d --name motostith-web --restart unless-stopped --network coolify   -v /var/www/motostith:/usr/share/nginx/html:ro -v /var/www/motostith.conf:/etc/nginx/conf.d/default.conf:ro   -l traefik.enable=true   -l traefik.http.middlewares.mx-https.redirectscheme.scheme=https   -l "traefik.http.routers.mx-http.rule=Host(\`$DOMINIO\`)"   -l traefik.http.routers.mx-http.entrypoints=http   -l traefik.http.routers.mx-http.middlewares=mx-https   -l "traefik.http.routers.mx-https.rule=Host(\`$DOMINIO\`)"   -l traefik.http.routers.mx-https.entrypoints=https   -l traefik.http.routers.mx-https.tls=true   -l traefik.http.routers.mx-https.tls.certresolver=letsencrypt   -l traefik.http.services.mx-web.loadbalancer.server.port=80   nginx:alpine >/dev/null

sleep 2
systemctl is-active motostith-server
ss -ulpn | grep 24680 || echo "AVISO: nada escucha en UDP 24680"
