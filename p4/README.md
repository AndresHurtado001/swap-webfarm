# P4 — Cortafuegos, anti-DDoS y filtrado HTTP

Sobre la granja de P3 se añade un **cortafuegos perimetral** dentro de cada
servidor web mediante `iptables`.

## Medidas implementadas

- Política por defecto `DROP` en `INPUT`, `FORWARD` y `OUTPUT`.
- Permiso de loopback y de conexiones establecidas.
- **Límite de conexiones simultáneas**: máximo 10 por IP (`connlimit`).
- **Rate limiting**: bloqueo tras 20 peticiones en 60 s (`recent`).
- Bloqueo de paquetes con flags TCP inválidos (escaneos).
- Cadena `WEB_FILTER` para inspección HTTP:
  - `UNION SELECT` (SQLi) → log + drop.
  - `' OR 1=1` y su versión URL-encoded → drop.
  - `<script>` (XSS) → drop.
  - Resto de tráfico → accept.
- HTTPS (443) permitido directamente desde el balanceador.

## Arranque

```bash
docker compose up -d --build
```

La configuración se aplica desde
`P4-andreshurtado-iptables-web/entrypoint.sh`, que ejecuta el script antes del
comando principal del contenedor.

## Pruebas

```bash
# Simula SQLi, XSS, connlimit y rate limiting desde el balanceador
./simular_ddos.sh

# Escanea puertos de los 8 servidores
./check_ports.sh
```

Los scripts asumen el contenedor del balanceador llamado `BalanceadorNginxSSL`
y los servidores `web1`–`web8`. Ajusta las variables si cambias los nombres.

## Advertencia

Las reglas están pensadas para una red de laboratorio aislada. El script
`simular_ddos.sh` genera tráfico agresivo contra la propia granja; no lo ejecutes
contra sistemas de terceros.
