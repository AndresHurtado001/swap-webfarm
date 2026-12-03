#!/bin/bash
# Ejecuta el script de iptables
./andreshurtado-iptables-web.sh
# Luego, ejecuta el comando principal del contenedor
exec "$@"