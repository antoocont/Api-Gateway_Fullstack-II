#!/usr/bin/env bash
# Instancia EC2 "db": MySQL 8. Ejecutar con sudo en Ubuntu 24.04.
# Uso: sudo DB_PASSWORD='clave' BACKEND_PRIVATE_IP='172.31.x.x' ./01-db.sh
set -euo pipefail
: "${DB_PASSWORD:?Falta DB_PASSWORD}"
: "${BACKEND_PRIVATE_IP:?Falta BACKEND_PRIVATE_IP (IP privada de la instancia backend)}"
DB_NAME="${DB_NAME:-saludtotal}"
DB_USER="${DB_USER:-saludtotal}"

apt-get update -y
DEBIAN_FRONTEND=noninteractive apt-get install -y mysql-server

# Escuchar en la red privada (el Security Group solo deja entrar al backend por 3306)
sed -i 's/^bind-address.*/bind-address = 0.0.0.0/' /etc/mysql/mysql.conf.d/mysqld.cnf
systemctl restart mysql

mysql <<SQL
CREATE DATABASE IF NOT EXISTS \`${DB_NAME}\` CHARACTER SET utf8mb4;
CREATE USER IF NOT EXISTS '${DB_USER}'@'${BACKEND_PRIVATE_IP}' IDENTIFIED BY '${DB_PASSWORD}';
GRANT ALL PRIVILEGES ON \`${DB_NAME}\`.* TO '${DB_USER}'@'${BACKEND_PRIVATE_IP}';
FLUSH PRIVILEGES;
SQL
systemctl enable mysql
echo "OK: MySQL listo. Base '${DB_NAME}', usuario '${DB_USER}'@'${BACKEND_PRIVATE_IP}'."
