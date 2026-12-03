# SWAP — Granja web, balanceo, TLS y defensa perimetral

Colección de las cinco prácticas de **Servidores Web de Altas Prestaciones**
(SWAP, Universidad de Granada). Cada práctica construye sobre la anterior hasta
llegar a una granja web completa con balanceo, HTTPS, cortafuegos y pruebas de
carga.

## Prácticas

| Práctica | Contenido | Tecnologías |
|---|---|---|
| [P1](p1/README.md) | Granja de 10 contenedores con IPs estáticas y script de gestión | Docker, Compose, Apache, Nginx |
| [P2](p2/README.md) | Balanceo de carga con Nginx y HAProxy | Nginx, HAProxy, health checks |
| [P3](p3/README.md) | HTTPS con cadena de certificación propia (raíz + intermedia) | OpenSSL, Apache, Nginx |
| [P4](p4/README.md) | Cortafuegos perimetral, anti-DDoS y filtrado HTTP | iptables, connlimit, `recent` |
| [P5](p5/README.md) | Benchmarking y pruebas de carga | Apache Benchmark, Locust |

Las memorias de cada práctica están en [`docs/`](docs/).

## Arquitectura general

```
                         ┌─────────────────────────────┐
   Cliente  ───────────► │  Balanceador (Nginx/HAProxy)│  192.168.10.50
                         └──────────────┬──────────────┘
                                        │ red_web 192.168.10.0/24
        ┌───────────┬───────────┬───────┴───────┬───────────┐
      web1        web2        web3   ...      web8
   192.168.10.2   .3          .4               .9
        └───────────┴───────────┴───────────────┘
                     red_servicios 192.168.20.0/24
```

- **red_web**: tráfico cliente → balanceador → servidores.
- **red_servicios**: red interna de servicios.
- Cada servidor web tiene IP fija para que el balanceador pueda referenciarlo.

## Requisitos

- Docker Engine + Docker Compose
- Linux (para `iptables` y las pruebas de red)
- `openssl` para regenerar certificados
- Opcional: `nmap`, `apache2-utils`, `locust`

## Puesta en marcha rápida

```bash
# Redes (solo si tu compose las declara como external)
docker network create --subnet=192.168.10.0/24 red_web
docker network create --subnet=192.168.20.0/24 red_servicios

cd p1
docker compose up -d --build
docker compose ps
```

Para la práctica 5, la granja se levanta desde `p5/P5-granjaweb`:

```bash
cd p5/P5-granjaweb
docker compose up -d --build
```

## Certificados

**Las claves privadas no se incluyen en el repositorio.** Solo se versionan los
certificados públicos (`.crt`) y las CSR. Para regenerar la cadena completa:

```bash
chmod +x scripts/generate-certs.sh
./scripts/generate-certs.sh p3/P3-andreshurtado-certificados andreshurtado
```

El script crea CA raíz, CA intermedia, certificado de servidor y `server_chain`.

## Seguridad

Este repositorio tiene fines **educativos**. Incluye deliberadamente:

- Contraseñas de ejemplo en configuraciones de laboratorio.
- Reglas de `iptables` pensadas para una red aislada.
- Un script que simula tráfico DDoS contra la propia granja.

No lo despliegues tal cual en producción. Rota cualquier credencial y revisa las
reglas antes de usarlas fuera del laboratorio.

## Estructura

```
swap-webfarm/
├── p1/                  # Granja base + maestro.sh
├── p2/                  # Balanceo Nginx / HAProxy
├── p3/                  # TLS con CA propia
├── p4/                  # iptables + anti-DDoS
├── p5/                  # AB + Locust
├── docs/                # Memorias P1–P5
└── scripts/
    └── generate-certs.sh
```

## Créditos

Prácticas de **SWAP**, Universidad de Granada. Diseño, configuración,
automatización y memorias: **Andrés Hurtado Morón**.

## Licencia

MIT para el código y las configuraciones. Las memorias son documentación
académica. Consulta [LICENSE](LICENSE).
