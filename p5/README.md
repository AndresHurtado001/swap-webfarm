# P5 — Benchmarking y pruebas de carga

Evaluación de rendimiento de la granja web de P4 con dos herramientas.

## Granja web

```bash
cd P5-granjaweb
docker compose up -d --build
docker compose ps
```

Hereda la configuración de P4 (Apache/Nginx + TLS + iptables). El balanceador
escucha en `192.168.10.50` (80/443).

> La red `red_web` debe existir como red externa:
> `docker network create --subnet=192.168.10.0/24 red_web`

## Apache Benchmark

```bash
cd P5-ab
docker compose up
```

Ejecuta tres pruebas de 10 000 peticiones con 100 de concurrencia:

| Prueba | Comando |
|---|---|
| HTTP | `ab -n 10000 -c 100 http://192.168.10.50/` |
| HTTPS | `ab -n 10000 -c 100 https://192.168.10.50/` |
| HTTPS + TLS 1.3 | `ab -n 10000 -c 100 -f TLSv1.3 https://192.168.10.50/` |

## Locust

```bash
cd P5-locust
docker compose up -d
```

Levanta un maestro (`192.168.10.70`, UI en `http://localhost:8089`) y 6 workers.
Lanza la prueba con 100 usuarios y tasa de 10 usuarios/s:

```bash
curl -X POST "http://localhost:8089/swarm" \
     -d "user_count=100&spawn_rate=10"
```

- `locustfile.py`: tarea básica contra `/index.php`.
- `locustfile_avanzado.py`: tareas ponderadas y escenarios adicionales.

## Guía completa

Consulta [RECREAR_PRACTICA5.md](RECREAR_PRACTICA5.md) para el paso a paso y la
interpretación de resultados.
