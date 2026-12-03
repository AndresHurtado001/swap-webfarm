# P2 — Balanceo de carga

Dos despliegues alternativos sobre la granja de P1. Ambos sirven 8 backends
Apache y exponen un panel de estadísticas.

## Variante Nginx

```bash
cd P2-andreshurtado-nginx
docker compose up -d --build
```

- Algoritmo `least_conn`.
- Pesos: `web1`–`web3` con peso 5, `web4`–`web8` con peso 1.
- `web9` actúa como `backup`.
- `max_fails=3 fail_timeout=30s`.
- Estadísticas en `http://localhost:8088/estadisticas_andreshurtado`.
- Log con nombre de backend, tiempo upstream y tiempo de petición.

## Variante HAProxy

```bash
cd P2-andreshurtado-haproxy
docker compose up -d --build
```

- Balanceo `roundrobin`.
- `maxconn 32` por servidor y checks activos.
- Panel de estadísticas en `http://localhost:9000/estadisticas_andreshurtado`
  (credenciales definidas en `haproxy.cfg`).

## Comparativa

| | Nginx | HAProxy |
|---|---|---|
| Algoritmo | `least_conn` + pesos | `roundrobin` |
| Backend de reserva | Sí (`backup`) | No |
| Estadísticas | `stub_status` | Panel completo |
| Configuración | `nginx.conf` | `haproxy.cfg` |
