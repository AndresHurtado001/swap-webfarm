#!/usr/bin/env bash
# swap_manager.sh — Script maestro de gestión de la granja web SWAP
# Uso:
#   bash swap_manager.sh start    → levanta granja + reglas de red
#   bash swap_manager.sh clean    → limpia logs
#   bash swap_manager.sh health   → health check + autoreinicio
#   bash swap_manager.sh update   → actualiza paquetes
#   bash swap_manager.sh          → ejecuta todo en orden

# set -e  → el script se detiene si cualquier comando falla
# set -u  → error si se usa una variable no definida
# set -o pipefail → un pipe falla si falla cualquier comando intermedio
set -euo pipefail

# ── Configuración de tu infraestructura ───────────────────────────────────
BR_WEB="br-eadc46f6d197"        # Interfaz bridge de red_web en el host
BR_SVC="br-8bdd13335579"        # Interfaz bridge de red_servicios en el host
#COMPOSE_DIR="$HOME/UGR/SWAP/p1" # Directorio donde está docker-compose.yml
#LOG_DIR="$COMPOSE_DIR/logs"     # Directorio donde se guardan los logs del script
TIMESTAMP=$(date '+%Y-%m-%d %H:%M:%S')  # Marca de tiempo para los logs

# Códigos de color ANSI para la salida por terminal
GREEN='\033[0;32m'
RED='\033[0;31m'
YELLOW='\033[1;33m'
NC='\033[0m' # NC = No Color, resetea el color al valor por defecto

# Crear el directorio de logs si no existe (-p no falla si ya existe)
mkdir -p logs

# Funciones auxiliares de salida con color
log()    { echo -e "${GREEN}[OK]${NC}   $1"; }   # Mensaje de éxito en verde
warn()   { echo -e "${YELLOW}[WARN]${NC} $1"; }  # Advertencia en amarillo
fail()   { echo -e "${RED}[FAIL]${NC} $1"; }     # Error en rojo
header() { echo -e "\n${YELLOW}════════ $1 ════════${NC}"; }  # Cabecera de sección

# ── Módulo 1: START ───────────────────────────────────────────────────────
do_start() {
    header "Levantando granja web"

    #cd "$COMPOSE_DIR"       # Moverse al directorio del proyecto
    docker compose up -d    # Levantar todos los contenedores en segundo plano (-d = detached)
    log "Contenedores levantados"

    sleep 2  # Esperar 2 segundos a que Docker cree las interfaces bridge en el host

    # Eliminar reglas previas para evitar duplicados si el script se ejecuta varias veces
    # 2>/dev/null silencia el error si la regla no existe
    # || true evita que set -e detenga el script si el comando falla
    sudo iptables -D DOCKER-USER -m state --state ESTABLISHED,RELATED -j ACCEPT 2>/dev/null || true
    sudo iptables -D DOCKER-USER -i $BR_WEB -o $BR_SVC -j ACCEPT 2>/dev/null || true
    sudo iptables -D DOCKER-USER -i $BR_SVC -o $BR_WEB -j DROP 2>/dev/null || true

    # Insertar reglas en la cadena DOCKER-USER (posición 1, 2, 3 = orden de evaluación)
    # Regla 1: permitir tráfico de conexiones ya establecidas (respuestas a peticiones iniciadas)
    sudo iptables -I DOCKER-USER 1 -m state --state ESTABLISHED,RELATED -j ACCEPT
    # Regla 2: permitir tráfico de red_web hacia red_servicios
    sudo iptables -I DOCKER-USER 2 -i $BR_WEB -o $BR_SVC -j ACCEPT
    # Regla 3: bloquear tráfico de red_servicios hacia red_web
    sudo iptables -I DOCKER-USER 3 -i $BR_SVC -o $BR_WEB -j DROP

    log "Reglas iptables aplicadas (red_web → red_servicios permitido, inverso bloqueado)"
}

do_stop() {
    header "Deteniendo granja web"

    # Detener y eliminar contenedores, redes y volúmenes definidos en docker-compose.yml
    docker compose down -v  # -v elimina los volúmenes asociados

    # Eliminar reglas iptables para limpiar el entorno
    sudo iptables -D DOCKER-USER -m state --state ESTABLISHED,RELATED -j ACCEPT 2>/dev/null || true
    sudo iptables -D DOCKER-USER -i $BR_WEB -o $BR_SVC -j ACCEPT 2>/dev/null || true
    sudo iptables -D DOCKER-USER -i $BR_SVC -o $BR_WEB -j DROP 2>/dev/null || true

    log "Granja detenida y reglas iptables eliminadas"
}

# ── Módulo 2: CLEAN ───────────────────────────────────────────────────────
do_clean() {
    header "Limpieza de logs"

    # Obtener la lista de contenedores cuyo nombre contiene "web"
    local CONTAINERS
    CONTAINERS=$(docker ps --filter "name=web" --format "{{.Names}}")

    # Rutas de logs de Apache (contenedores web1–web8)
    local APACHE_LOGS=(
        /var/log/apache2/access.log
        /var/log/apache2/error.log
        /var/log/apache2/other_vhosts_access.log
    )

    # Rutas de logs de Nginx (contenedores web9–web10)
    local NGINX_LOGS=(
        /var/log/nginx/access.log
        /var/log/nginx/error.log
    )

    # Iterar sobre cada contenedor con read para manejar correctamente los saltos de línea
    while IFS= read -r C; do
        # Extraer el número del nombre del contenedor (web1 → 1, web10 → 10)
        NUM=$(echo "$C" | grep -o '[0-9]*')

        # Seleccionar qué lista de logs usar según si es Apache o Nginx
        if [[ "$NUM" -le 8 ]]; then
            LOGS=("${APACHE_LOGS[@]}")   # web1–web8 usan Apache
        else
            LOGS=("${NGINX_LOGS[@]}")    # web9–web10 usan Nginx
        fi

        # Vaciar cada archivo de log dentro del contenedor
        for LOG_FILE in "${LOGS[@]}"; do
            # test -f comprueba que el archivo existe antes de vaciarlo
            # truncate -s 0 vacía el archivo sin eliminarlo (Apache/Nginx siguen escribiendo)
            docker exec "$C" bash -c \
                "test -f $LOG_FILE && truncate -s 0 $LOG_FILE" \
                && log "$C: $LOG_FILE vaciado" \
                || warn "$C: $LOG_FILE no existe, omitiendo"
        done
    done <<< "$CONTAINERS"  # <<< pasa la variable como stdin del while

    # Registrar la limpieza en el log del script
    echo "Limpieza completada: $TIMESTAMP" >> "logs/clean.log"
    log "Limpieza completada"
}

# ── Módulo 3: HEALTH CHECK ────────────────────────────────────────────────
do_health() {
    header "Health check"

    local PASS=0 FAIL=0   # Contadores de contenedores OK y fallidos
    local CONTAINERS
    CONTAINERS=$(docker ps --filter "name=web" --format "{{.Names}}")

    while IFS= read -r C; do #para cada contenedor, ejecutar curl para comprobar que responde con HTTP 200

        # Ejecuta curl dentro del contenedor para comprobar que Apache/Nginx responden
        # -s = silencioso (sin barra de progreso)
        # -o /dev/null = descartar el cuerpo de la respuesta
        # -w "%{http_code}" = imprimir solo el código HTTP
        # || echo "000" = si curl falla (contenedor caído), devolver 000
        HTTP_CODE=$(docker exec "$C" \
            curl -s -o /dev/null -w "%{http_code}" http://localhost/ \
            2>/dev/null || echo "000")

        if [[ "$HTTP_CODE" == "200" ]]; then
            log "$C — HTTP $HTTP_CODE"
            PASS=$((PASS + 1))   # Incrementar contador de éxitos
        else
            fail "$C — HTTP $HTTP_CODE"
            FAIL=$((FAIL + 1))   # Incrementar contador de fallos
            warn "Reiniciando $C..."
            # Reiniciar el contenedor; si falla el reinicio, reportar error
            docker restart "$C" > /dev/null 2>&1 \
                && log "$C reiniciado correctamente" \
                || fail "No se pudo reiniciar $C"
        fi
    done <<< "$CONTAINERS"

    # Guardar resultado en el log del script
    echo "[$TIMESTAMP] OK=$PASS FAIL=$FAIL" >> "logs/health.log"
    echo ""
    log "Resultado: $PASS OK  |  $FAIL FAIL"
}

# ── Módulo 4: UPDATE ──────────────────────────────────────────────────────
do_update() {
    header "Actualización de paquetes"

    local CONTAINERS
    CONTAINERS=$(docker ps --filter "name=web" --format "{{.Names}}")

    while IFS= read -r C; do
        warn "Actualizando $C..."
        # Ejecutar apt-get dentro del contenedor en modo silencioso (-qq)
        # apt-get update  → refresca la lista de paquetes disponibles
        # apt-get upgrade → instala las versiones más recientes de los paquetes instalados
        # -y              → responde sí automáticamente a todas las preguntas
        docker exec "$C" bash -c \
            "apt-get update -qq && apt-get upgrade -y -qq" \
            && log "$C actualizado correctamente" \
            || fail "$C: error durante la actualización"
    done <<< "$CONTAINERS"

    # Registrar la actualización en el log del script
    echo "[$TIMESTAMP] Actualización completada" >> "logs/update.log"
    log "Todos los contenedores actualizados"
}

# ── Módulo 5: MONITOR ─────────────────────────────────────────────────────
do_monitor() {
    header "Monitoreo y diagnóstico"

    local CONTAINERS
    CONTAINERS=$(docker ps --filter "name=web" --format "{{.Names}}")

    # ── Sección 1: CPU y memoria de todos los contenedores a la vez ────────
    # --no-stream hace una sola lectura en lugar de streaming continuo
    # --format personaliza las columnas que se muestran
    echo -e "\n${YELLOW}── Uso de recursos ──${NC}"
    docker stats --no-stream \
        --format "  {{.Name}}: CPU={{.CPUPerc}}  MEM={{.MemUsage}}" \
        $(docker ps --filter "name=web" --format "{{.Names}}" | tr '\n' ' ')

    # ── Secciones por contenedor ───────────────────────────────────────────
    while IFS= read -r C; do
        echo -e "\n${YELLOW}── $C ──${NC}"

        # Detectar si es Apache (web1-8) o Nginx (web9-10)
        NUM=$(echo "$C" | grep -o '[0-9]*')

        # ── Puertos en escucha ─────────────────────────────────────────────
        # -t = TCP, -u = UDP, -l = solo los que escuchan, -n = IPs numéricas, -p = proceso
        echo -e "${GREEN}  Puertos en escucha:${NC}"
        docker exec "$C" netstat -tulnp 2>/dev/null \
            | grep -E "LISTEN" \
            | awk '{printf "    %-10s %-25s %s\n", $1, $4, $7}' \
            || warn "  netstat no disponible en $C"

        # ── Conexiones activas establecidas ───────────────────────────────
        # Contar cuántas conexiones ESTABLISHED hay en este momento
        CONN=$(docker exec "$C" netstat -an 2>/dev/null \
            | grep -c "ESTABLISHED" || echo "0")
        echo -e "${GREEN}  Conexiones ESTABLISHED:${NC} $CONN"


    done <<< "$CONTAINERS"

    echo ""
    log "Diagnóstico completado"
}


do_info(){
    header "Información de contenedores"

    for C in $(docker ps --filter "name=web" --format "{{.Names}}"); do
        echo "Contenedor: $C"

        docker inspect "$C" \
        --format '{{range $net, $v := .NetworkSettings.Networks}}{{printf "  Red: %s | IP: %s\n" $net $v.IPAddress}}{{end}}' \
        || warn "No se pudo inspeccionar $C"

        echo ""
    done

    docker ps -a --format "table {{.Names}}\t{{.Status}}\t{{.Ports}}\t{{.RunningFor}}\t{{.Image}}" | column -t
}


# ── Dispatcher ────────────────────────────────────────────────────────────
# ${1:-all} usa el primer argumento si existe, o "all" si no se pasa ninguno
case "${1:-all}" in
    start)  do_start ;;   # Solo levantar granja + reglas de red
    stop)  do_stop ;;    # Solo detener granja + eliminar reglas de red
    clean)  do_clean ;;   # Solo limpiar logs
    health) do_health ;;  # Solo health check
    update) do_update ;; # Solo actualizar paquetes
    monitor) do_monitor ;;  # Solo monitoreo
    info) do_info ;; # Solo información de contenedores
    all)                  # Sin argumentos: ejecutar todo en orden lógico
        do_start
        do_health
        do_clean
        do_update
        do_monitor
        do_info
        ;;
    *)  # Cualquier otro argumento muestra el uso correcto
        echo "Uso: $0 {start|stop|clean|health|update|monitor|info|all}"
        exit 1
        ;;
esac