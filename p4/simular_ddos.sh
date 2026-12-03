#!/bin/bash

BAL="BalanceadorNginxSSL"
WEB="web1"
URL="http://192.168.10.2:80"
TOUT="--connect-timeout 3"

echo "=== SIMULACION DDoS ==="
echo ""

# --- Antes de empezar, contadores iniciales ---
echo "--- Contadores iniciales ---"
docker exec $WEB iptables -L WEB_FILTER -v | tail -n +3
docker exec $WEB iptables -L INPUT -v | grep -E "connlimit|DDOS|tcp-flags"
echo ""

echo "[1] SQLi"
if docker exec $BAL curl -s $TOUT "$URL/?user=admin%27%20OR%201=1--" -w "%{http_code}" -o /dev/null 2>/dev/null; then
    echo "  -> RESPONDE (no bloqueado)"
else
    echo "  -> BLOQUEADO (sin respuesta)"
fi
docker exec $WEB iptables -L WEB_FILTER -v | grep "DROP" | grep -v "ACCEPT" | awk '{print "  WEB_FILTER DROP: " $1 " paquetes"}'

echo ""
echo "[2] XSS"
if docker exec $BAL curl -s $TOUT "$URL/?msg=<script>alert(1)</script>" -w "%{http_code}" -o /dev/null 2>/dev/null; then
    echo "  -> RESPONDE (no bloqueado)"
else
    echo "  -> BLOQUEADO (sin respuesta)"
fi
docker exec $WEB iptables -L WEB_FILTER -v | grep "DROP" | grep -v "ACCEPT" | awk '{print "  WEB_FILTER DROP: " $1 " paquetes"}'

echo ""
echo "[3] Trafico normal"
if docker exec $BAL curl -s $TOUT "$URL/" -w "%{http_code}" -o /dev/null 2>/dev/null; then
    echo "  -> OK (responde)"
else
    echo "  -> FALLO"
fi
docker exec $WEB iptables -L WEB_FILTER -v | tail -n1 | awk '{print "  WEB_FILTER ACCEPT: " $1 " paquetes"}'

echo ""
echo "[4] connlimit (15 conexiones simultaneas)"
docker exec $BAL bash -c '
for i in $(seq 1 15); do
    curl -s -o /dev/null --limit-rate 50 '"$URL"' &
done
sleep 3
'
docker exec $WEB iptables -L INPUT -v | grep "#conn" | awk '{if ($1==0) print "  connlimit: 0 descartes"; else print "  connlimit: " $1 " descartados"}'

echo ""
echo "[5] rate limiting (25 peticiones rapidas)"
for i in $(seq 1 25); do
    docker exec $BAL curl -s $TOUT "$URL/" > /dev/null 2>&1
done
docker exec $WEB iptables -L INPUT -v | grep "DDOS" | tail -1 | awk '{if ($1==0) print "  rate limiting: 0 descartes"; else print "  rate limiting: " $1 " descartados"}'

echo ""
echo "=== CONTADORES FINALES ==="
docker exec $WEB iptables -L INPUT -v | grep -E "DROP|connlimit|DDOS|tcp-flags"
echo ""
docker exec $WEB iptables -L WEB_FILTER -v | tail -n +3
