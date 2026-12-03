#!/bin/bash

BAL="BalanceadorNginxSSL"
echo "Escaneando puertos de todos los servidores web desde el balanceador..."
echo ""

for i in $(seq 1 8); do
    IP="192.168.10.$((i+1))"
    echo "=== web$i ($IP) ==="
    docker exec $BAL nmap -sS -p 22,80,443,3306,8080 $IP 2>/dev/null | grep -E "^[0-9]|PORT"
    echo ""
done
