#!/usr/bin/env bash
# Instancia EC2 "backend": Spring Boot en :8080 (solo accesible desde el gateway).
# Uso: sudo DB_HOST=<ip privada db> DB_PASSWORD=... JWT_SECRET=<32+ caracteres> ./02-backend.sh
set -euo pipefail
: "${DB_HOST:?Falta DB_HOST}"; : "${DB_PASSWORD:?Falta DB_PASSWORD}"; : "${JWT_SECRET:?Falta JWT_SECRET}"
REPO="${BACKEND_REPO:-https://github.com/Matiasdyv/EvaluacionParcial3-FullstackII.git}"
DB_NAME="${DB_NAME:-saludtotal}"; DB_USER="${DB_USER:-saludtotal}"
[ "${#JWT_SECRET}" -ge 32 ] || { echo "JWT_SECRET debe tener al menos 32 caracteres"; exit 1; }

apt-get update -y
DEBIAN_FRONTEND=noninteractive apt-get install -y openjdk-21-jdk-headless git

id saludtotal &>/dev/null || useradd --system --create-home --shell /usr/sbin/nologin saludtotal
sudo -u saludtotal bash -c "
  cd ~ && rm -rf backend-src && git clone '$REPO' backend-src &&
  cd backend-src && chmod +x mvnw && ./mvnw -B clean package -DskipTests &&
  cp target/*.jar ~/backend.jar"

install -d -m 750 /etc/saludtotal
cat > /etc/saludtotal/backend.env <<ENV
SPRING_PROFILES_ACTIVE=prod
DB_HOST=${DB_HOST}
DB_NAME=${DB_NAME}
DB_USER=${DB_USER}
DB_PASSWORD=${DB_PASSWORD}
JWT_SECRET=${JWT_SECRET}
SERVER_PORT=8080
ENV
chmod 640 /etc/saludtotal/backend.env; chgrp saludtotal /etc/saludtotal/backend.env

cat > /etc/systemd/system/saludtotal-backend.service <<'UNIT'
[Unit]
Description=SaludTotal Backend (Spring Boot)
After=network.target

[Service]
User=saludtotal
EnvironmentFile=/etc/saludtotal/backend.env
ExecStart=/usr/bin/java -Xmx512m -jar /home/saludtotal/backend.jar
Restart=on-failure
RestartSec=5

[Install]
WantedBy=multi-user.target
UNIT
systemctl daemon-reload && systemctl enable --now saludtotal-backend
echo "OK: backend iniciado. Logs: journalctl -u saludtotal-backend -f"
