# Práctica 5 SWAP — Benchmarking y Rendimiento de la Granja Web

Guía paso a paso para reproducir todas las pruebas.

---

## Requisitos previos

```bash
# Redes Docker (crear solo si no existen)
docker network create --subnet=192.168.10.0/24 red_web
docker network create --subnet=192.168.20.0/24 red_servicios
```

---

## 0. Estructura de directorios

```
P5/
├── P5-granjaweb/                    # Granja web (hereda de P4)
│   ├── docker-compose.yml
│   ├── P4-andreshurtado-apache/     # Apache + SSL
│   ├── P4-andreshurtado-nginx/      # Nginx balanceador
│   ├── P4-andreshurtado-certificados/  # Certificados SSL
│   ├── P4-andreshurtado-iptables-web/ # IPTABLES + entrypoint
│   └── web_andreshurtado/           # index.php, info.php
├── P5-ab/                           # Apache Benchmark
│   ├── DockerFileAb                 # Dockerfile mínimo (Debian + apache2-utils)
│   └── docker-compose.yml           # IP 192.168.10.60
├── P5-locust/                       # Locust
│   ├── docker-compose.yml           # master (192.168.10.70) + 6 workers
│   ├── locustfile.py                # Tarea básica (B3)
│   └── locustfile_avanzado.py       # Tareas ponderadas (A1)
├── HurtadoMoronAndresP5.tex        # Memoria LaTeX
└── HurtadoMoronAndresP5.pdf        # PDF generado
```

> **Importante:** Los directorios dentro de `P5-granjaweb` mantienen el nombre `P4-*` de la práctica anterior, tal como especifica el guion.

---

## 1. Desplegar la granja web

```bash
cd P5-granjaweb
docker compose build    # Construye imágenes Apache y Nginx (tag :p5)
docker compose up -d    # Lanza 8 servidores web + balanceador
docker compose ps       # Verificar: todos deben estar "Up"
```

Salida esperada:

```
NAME                  SERVICE               STATUS   PORTS
BalanceadorNginxSSL   balanceador-nginx-ssl  Up       ...
web1                  web1                   Up       ...
web2                  web2                   Up       ...
...                   ...                    ...      ...
web8                  web8                   Up       ...
```

---

## 2. Pruebas con Apache Benchmark

```bash
cd P5-ab
docker compose up
```

Esto construye la imagen `andreshurtado-ab-image:p5` y ejecuta automáticamente **3 pruebas**:

| # | Protocolo | Comando |
|---|-----------|---------|
| 1 | HTTP      | `ab -n 10000 -c 100 http://192.168.10.50:80/` |
| 2 | HTTPS     | `ab -n 10000 -c 100 https://192.168.10.50:443/` |
| 3 | HTTPS+TLSv1.3 | `ab -n 10000 -c 100 -f TLSv1.3 https://192.168.10.50:443/` |

Al terminar, el contenedor se detiene. Para limpiar:

```bash
docker compose down
```

---

## 3. Pruebas con Locust

### 3.1 Desplegar master + 6 workers

```bash
cd P5-locust
docker compose up -d
```

Esto levanta:
- `master-andreshurtado` → IP `192.168.10.70`, web UI en puerto `8089`
- 6 workers (`worker-andreshurtado-1` a `-6`)

Verificar que todos los workers se conectan:

```bash
docker compose logs --tail=10
```

Debe mostrar: `"6 workers connected."`

> **Nota para sistemas con SELinux:** si los contenedores no encuentran el archivo `locustfile.py`, añadir `:z` al final del volumen en `docker-compose.yml`: `./:/mnt/locust:z`

### 3.2 Iniciar prueba (100 usuarios)

```bash
curl -X POST "http://localhost:8089/swarm" \
     -d "user_count=100&spawn_rate=10"
```

### 3.3 Consultar resultados en vivo

```bash
curl -s "http://localhost:8089/stats/requests" | python3 -c "
import sys, json
data = json.load(sys.stdin)
for s in data['stats']:
    if s['method'] != '':
        print(f\"{s['method']} {s['name']}: {s['num_requests']} requests, {s['num_failures']} failures, avg={s['avg_response_time']:.2f}ms, median={s['median_response_time']}ms, p95={s['response_time_percentile_0.95']}ms, rps={s['total_rps']:.2f}\")
print(f\"Total RPS: {data['total_rps']:.2f} | Fail ratio: {data['fail_ratio']*100:.1f}% | Users: {data['user_count']} | Workers: {data['worker_count']}\")
"
```

### 3.4 Interfaz web (opcional)

Abrir en navegador: `http://localhost:8089`

Parámetros:
- **Number of users**: 100
- **Spawn rate**: 10
- **Host**: `https://192.168.10.50:443`
- Click **"Start swarming"**

### 3.5 Detener y limpiar

```bash
curl -X POST "http://localhost:8089/stop"
docker compose down
```

---

## 4. Tarea Avanzada A1 — Locustfile con tareas ponderadas

El archivo `locustfile_avanzado.py` incluye:

| Tarea | Peso | Descripción |
|-------|------|-------------|
| `ver_portada()` | 3 | Carga `index.php` (más frecuente) |
| `ver_info()` | 2 | Carga `info.php` |
| `busqueda()` | 1 | GET con parámetro `?s=` + término aleatorio |
| `carga_pagina_estatica()` | 1 | Carga `/` |
| `on_start()` | — | Visita portada al iniciar sesión |

Tiempo de espera entre tareas: `between(0.5, 3)` segundos.

Para usarlo:

```bash
cd P5-locust
# Editar docker-compose.yml y cambiar:
#   locustfile.py → locustfile_avanzado.py
# en la línea command: del master y los workers
docker compose up -d
```

---

## 5. Apagar todo (limpieza completa)

```bash
cd P5-granjaweb && docker compose down
cd P5-locust    && docker compose down
cd P5-ab        && docker compose down
```

---

## 6. Compilar la memoria LaTeX

```bash
cd /home/andres/UGR/SWAP/p5
pdflatex HurtadoMoronAndresP5.tex
```

**Antes de compilar:** coloca las capturas de pantalla en el mismo directorio y ajusta los `\includegraphics` del .tex. Nombres sugeridos:

| Captura | Archivo |
|---------|---------|
| Contenedores granja web activos | `captura_containers_up.png` |
| Salida AB — prueba HTTP | `captura_ab_http.png` |
| Salida AB — prueba HTTPS | `captura_ab_https.png` |
| Interfaz web de Locust | `captura_locust_web.png` |
| Workers conectados al master | `captura_locust_workers.png` |
| Gráficos de rendimiento Locust | `captura_locust_graficos.png` |

---

## 7. Resultados esperados (aproximados)

| Prueba | Req/s | Tiempo medio | Fallos |
|--------|-------|-------------|--------|
| AB HTTP (80) | ~44.000 | ~2 ms | 0 |
| AB HTTPS (443) | ~1.260 | ~79 ms | 0 |
| AB HTTPS TLSv1.3 | ~1.270 | ~78 ms | 0 |
| Locust (100 usuarios) | ~33 | ~2 ms | 0 |

**Análisis rápido:** HTTPS es ~35x más lento que HTTP debido al handshake TLS (~75 ms de media). Locust genera menos RPS porque introduce pausas realistas entre peticiones. No se registraron fallos en ninguna prueba.

---

## 8. Archivos del ZIP (`HurtadoMoronAndresP5.zip`)

```
HurtadoMoronAndresP5.zip
├── P5-granjaweb/
│   ├── docker-compose.yml
│   ├── P4-andreshurtado-apache/
│   │   ├── DockerFileApacheP4
│   │   └── andreshurtado-apache-ssl.conf
│   ├── P4-andreshurtado-nginx/
│   │   ├── DockerFileNginxP4
│   │   └── andreshurtado-nginx-ssl.conf
│   ├── P4-andreshurtado-certificados/
│   │   ├── certificado_andreshurtado.crt
│   │   └── certificado_andreshurtado.key
│   ├── P4-andreshurtado-iptables-web/
│   │   ├── andreshurtado-iptables-web.sh
│   │   └── entrypoint.sh
│   └── web_andreshurtado/
│       ├── index.php
│       └── info.php
├── P5-ab/
│   ├── DockerFileAb
│   └── docker-compose.yml
├── P5-locust/
│   ├── docker-compose.yml
│   ├── locustfile.py
│   └── locustfile_avanzado.py
├── HurtadoMoronAndresP5.tex
└── RECREAR_PRACTICA5.md
```
