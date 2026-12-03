# P1 — Granja web base

Despliegue de una granja de **10 contenedores** sobre dos redes Docker con IPs
estáticas:

- 8 servidores **Apache** (`web1`–`web8`) en `192.168.10.2`–`.9`.
- 2 servidores **Nginx** (`web9`, `web10`) en `192.168.10.10`–`.11`.
- Red `red_web` (`192.168.10.0/24`) y red `red_servicios` (`192.168.20.0/24`).

Los puertos del host `8080`–`8089` se mapean al puerto 80 de cada contenedor.

## Arranque

```bash
docker compose up -d --build
docker compose ps
curl http://localhost:8080/
```

## Script maestro

`maestro.sh` automatiza el ciclo de vida:

```bash
./maestro.sh start    # levanta la granja y aplica reglas iptables
./maestro.sh health   # health check + autoreinicio
./maestro.sh clean    # limpia logs
./maestro.sh update   # actualiza paquetes
./maestro.sh          # ejecuta todo en orden
```

Antes de usarlo, ajusta `BR_WEB` y `BR_SVC` a las interfaces bridge reales:

```bash
docker network inspect p1_red_web --format '{{.Id}}'
docker network inspect p1_red_servicios --format '{{.Id}}'
```

Las reglas permiten `red_web → red_servicios` y bloquean el sentido inverso.
Requiere `sudo` para `iptables`.

## Estructura

```
p1/
├── docker-compose.yml
├── DockerfileApache_andreshurtado
├── DockerfileNginx_andreshurtado
├── maestro.sh
├── nginx/nginx.conf
└── web_andreshurtado/
```
