#!/bin/sh

# Borrar reglas de las cadenas
iptables -F

# Borrar cadenas personalizadas
iptables -X

# Limpiar tabla NAT
iptables -t nat -F
iptables -t nat -X

# Limpiar tabla mangle
iptables -t mangle -F
iptables -t mangle -X

# Limpiar tabla raw
iptables -t raw -F
iptables -t raw -X

# Resetear contadores
iptables -Z

iptables -P INPUT DROP
iptables -P FORWARD DROP
iptables -P OUTPUT DROP

# Loopback
iptables -A INPUT -i lo -j ACCEPT
iptables -A OUTPUT -o lo -j ACCEPT

# Cadena WEB_FILTER para inspeccionar HTTP
iptables -N WEB_FILTER

# --- Protección contra DDoS (ANTES de WEB_FILTER) ---

# Limitar conexiones simultáneas por IP (máx 10 por IP)
iptables -A INPUT -p tcp -s 192.168.10.50 --dport 80 --syn \
    -m connlimit --connlimit-above 10 --connlimit-mask 32 \
    -j DROP

# Bloquear IP que supere 20 peticiones en 60 segundos
iptables -A INPUT -p tcp -s 192.168.10.50 --dport 80 \
    -m recent --name DDOS --set
iptables -A INPUT -p tcp -s 192.168.10.50 --dport 80 \
    -m recent --name DDOS --rcheck --seconds 60 --hitcount 20 \
    -j DROP

# Bloquear escaneo de puertos (paquetes con flags inválidos)
iptables -A INPUT -p tcp --tcp-flags ALL NONE -j DROP
iptables -A INPUT -p tcp --tcp-flags ALL ALL -j DROP

# Enviar HTTP del balanceador a WEB_FILTER (después de DDoS)
iptables -A INPUT -p tcp -s 192.168.10.50 --dport 80 -j WEB_FILTER

# HTTPS directo del balanceador
iptables -A INPUT -p tcp -s 192.168.10.50 --dport 443 -j ACCEPT

# Conexiones establecidas (después de todo lo anterior)
iptables -A INPUT -m conntrack --ctstate ESTABLISHED,RELATED -j ACCEPT
iptables -A OUTPUT -m conntrack --ctstate NEW,ESTABLISHED,RELATED -j ACCEPT

# SQLi
iptables -A WEB_FILTER \
-m string \
--algo bm \
--string "UNION SELECT" \
-j LOG \
--log-prefix "SQLI: "

iptables -A WEB_FILTER \
-m string \
--algo bm \
--string "UNION SELECT" \
-j DROP

# XSS
iptables -A WEB_FILTER \
-m string \
--algo bm \
--string "<script>" \
-j DROP

# SQLi clásica (literal)
iptables -A WEB_FILTER \
-m string \
--algo bm \
--string "' OR 1=1" \
-j DROP

# SQLi clásica (URL-encoded)
iptables -A WEB_FILTER \
-m string \
--algo bm \
--string "%27%20OR%201=1" \
-j DROP

# Tráfico limpio
iptables -A WEB_FILTER -j ACCEPT

