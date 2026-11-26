# Despliegue en AWS EC2

Se crean **4 instancias** EC2 (Ubuntu Server 24.04, `t3.micro`/`t3.small`). Si tu cuenta limita instancias,
`db` y `backend` pueden ir en la misma (usa `DB_HOST=localhost` y `BACKEND_PRIVATE_IP=127.0.0.1`).

| Instancia | Script | Puerto | Quién puede entrar |
|---|---|---|---|
| `st-db` | `01-db.sh` | 3306 | solo el Security Group de `st-backend` |
| `st-backend` | `02-backend.sh` | 8080 | solo el Security Group de `st-gateway` |
| `st-gateway` | `03-gateway.sh` | 80 | Internet (0.0.0.0/0) |
| `st-frontend` | `04-frontend.sh` | 80 | Internet (0.0.0.0/0) |

Todas: puerto 22 (SSH) solo desde tu IP. Asigna una **Elastic IP** a `st-gateway` y `st-frontend`
(si no, la IP pública cambia al detener la instancia y hay que recompilar el frontend).

## Orden (cada dependencia necesita datos de la anterior)
1. **Crear los Security Groups** (`sg-db`, `sg-backend`, `sg-gateway`, `sg-front`) con las reglas de la tabla;
   en `sg-db` y `sg-backend` el origen es el Security Group, no una IP.
2. **`st-db`**: copiar la carpeta `deploy/` y ejecutar
   `sudo DB_PASSWORD='...' BACKEND_PRIVATE_IP='<IP privada de st-backend>' ./01-db.sh`
3. **`st-backend`**:
   `sudo DB_HOST='<IP privada de st-db>' DB_PASSWORD='...' JWT_SECRET='<32+ caracteres>' ./02-backend.sh`
   (las tablas, los roles, los médicos y el admin inicial se crean solos al primer arranque).
4. **`st-gateway`**:
   `sudo GATEWAY_REPO='https://github.com/<tu-usuario>/<repo-gateway>.git' BACKEND_URL='http://<IP privada de st-backend>:8080' CORS_ALLOWED_ORIGINS='http://<IP pública de st-frontend>' ./03-gateway.sh`
5. **`st-frontend`**: `sudo VITE_API_URL='http://<IP pública de st-gateway>' ./04-frontend.sh`

## Verificación
```bash
curl http://<GATEWAY>/actuator/health                 # {"status":"UP"}
curl http://<GATEWAY>/api/v1/especialidades           # lista de especialidades (pasó por el gateway hasta MySQL)
curl -i http://<BACKEND-PUBLICO>:8080/api/v1/medicos  # debe FALLAR (el backend no es público)
```
Luego abre `http://<IP del frontend>`, regístrate, inicia sesión y agenda una cita.
Swagger vía gateway: `http://<GATEWAY>/swagger-ui/index.html`.

## Operación
```bash
journalctl -u saludtotal-backend -f       # logs del backend
journalctl -u saludtotal-gateway -f       # logs del gateway (incluye X-Request-Id)
sudo systemctl restart saludtotal-gateway
```

## Notas de seguridad
- Los secretos (`DB_PASSWORD`, `JWT_SECRET`) quedan en `/etc/saludtotal/*.env` (permiso 640), no en Git.
- El administrador inicial del backend es `admin@duoc.cl` con clave `admin123` (definida en `DataInitializer`):
  **cámbiala** después del primer ingreso, porque la instancia queda expuesta a Internet.
- El backend permite cualquier origen CORS (`setAllowedOriginPatterns("*")`). Con el gateway esto ya no
  afecta al navegador, pero puedes restringirlo al gateway si quieres.
- Esta configuración usa HTTP. Para HTTPS pon un Application Load Balancer con certificado (ACM) delante del gateway y del frontend.
