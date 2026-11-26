#!/usr/bin/env bash
# Instancia EC2 "gateway": Spring Cloud Gateway, único punto público de la API (puerto 80).
# Uso: sudo GATEWAY_REPO=<url git del gateway> BACKEND_URL=http://<ip privada backend>:8080 \
#           CORS_ALLOWED_ORIGINS=http://<ip o dominio del frontend> ./03-gateway.sh
set -euo pipefail
: "${GATEWAY_REPO:?Falta GATEWAY_REPO}"; : "${BACKEND_URL:?Falta BACKEND_URL}"; : "${CORS_ALLOWED_ORIGINS:?Falta CORS_ALLOWED_ORIGINS}"

apt-get update -y
DEBIAN_FRONTEND=noninteractive apt-get install -y openjdk-21-jdk-headless git maven

id gateway &>/dev/null || useradd --system --create-home --shell /usr/sbin/nologin gateway
sudo -u gateway bash -c "
  cd ~ && rm -rf gateway-src && git clone '$GATEWAY_REPO' gateway-src &&
  cd gateway-src && mvn -B clean package -DskipTests && cp target/*.jar ~/gateway.jar"

install -d -m 750 /etc/saludtotal
cat > /etc/saludtotal/gateway.env <<ENV
PORT=80
BACKEND_URL=${BACKEND_URL}
CORS_ALLOWED_ORIGINS=${CORS_ALLOWED_ORIGINS}
ENV
chgrp gateway /etc/saludtotal/gateway.env; chmod 640 /etc/saludtotal/gateway.env

cat > /etc/systemd/system/saludtotal-gateway.service <<'UNIT'
[Unit]
Description=SaludTotal API Gateway
After=network.target

[Service]
User=gateway
EnvironmentFile=/etc/saludtotal/gateway.env
ExecStart=/usr/bin/java -Xmx384m -jar /home/gateway/gateway.jar
# Permite escuchar en el puerto 80 sin ser root
AmbientCapabilities=CAP_NET_BIND_SERVICE
Restart=on-failure
RestartSec=5

[Install]
WantedBy=multi-user.target
UNIT
systemctl daemon-reload && systemctl enable --now saludtotal-gateway
echo "OK: gateway iniciado. Prueba: curl http://localhost/actuator/health"
