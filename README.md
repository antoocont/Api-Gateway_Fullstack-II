# SaludTotal – API Gateway

Gateway de entrada del sistema, hecho con **Spring Cloud Gateway** (Spring Boot 4.0, Java 21).
El frontend ya no llama al backend directamente: todo pasa por el gateway.

```
React (nginx, EC2 frontend) ──► API Gateway (EC2 gateway :80) ──► Backend Spring Boot (EC2 backend :8080) ──► MySQL (EC2 db :3306)
```

## Qué hace
| Función | Detalle |
|---|---|
| Ruteo | `/api/v1/**` → backend. También publica Swagger (`/swagger-ui/**`, `/v3/api-docs/**`). |
| CORS centralizado | Solo acepta el origen del frontend (`CORS_ALLOWED_ORIGINS`). Elimina cabeceras CORS duplicadas del backend. |
| Reintentos | Reintenta 2 veces las peticiones `GET` si el backend responde 502/503. |
| Trazabilidad | Agrega `X-Request-Id` a cada petición (llega al backend y vuelve al cliente) y registra método, ruta, estado y duración. |
| Salud | `/actuator/health` y `/actuator/gateway/routes` (rutas activas). |
| Token JWT | Se reenvía tal cual en `Authorization`; **la validación y los roles siguen en el backend**. |

## Configuración (variables de entorno)
| Variable | Por defecto | Uso |
|---|---|---|
| `PORT` | `8080` | Puerto del gateway (en EC2 se usa `80`). |
| `BACKEND_URL` | `http://localhost:8080` | URL **privada** del backend. |
| `CORS_ALLOWED_ORIGINS` | `http://localhost:5173` | Origen(es) del frontend, separados por coma. |

## Ejecutar en local
```bash
# 1) Backend en el puerto 8081 (ver README del backend)
# 2) Gateway
BACKEND_URL=http://localhost:8081 ./mvnw spring-boot:run   # en Windows: .\mvnw spring-boot:run
# 3) Frontend: en .env poner VITE_API_URL=http://localhost:8080
```

## Pruebas
```bash
./mvnw test   # en Windows: .\mvnw test
```
`GatewayRoutingTest` levanta el gateway y un backend falso: comprueba el ruteo de `/api/v1`, el reenvío de
`Authorization`, el `X-Request-Id`, el 404 de rutas desconocidas y el CORS.

## Despliegue en EC2
Ver [`deploy/README.md`](deploy/README.md).
