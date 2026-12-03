#!/usr/bin/env bash
# Genera una cadena de certificación completa para las prácticas SWAP.
#
# Uso:
#   ./scripts/generate-certs.sh [directorio_salida] [nombre]
#
# Ejemplo:
#   ./scripts/generate-certs.sh p3/P3-andreshurtado-certificados andreshurtado
set -euo pipefail

OUT="${1:-certs}"
NAME="${2:-andreshurtado}"
SUBJ_BASE="/C=ES/ST=Granada/L=Granada/O=UGR SWAP/OU=$NAME"

mkdir -p "$OUT"
cd "$OUT"

echo "[1/6] CA raíz"
openssl genrsa -out "ca_root_${NAME}.key" 4096
openssl req -x509 -new -nodes -key "ca_root_${NAME}.key" -sha256 -days 3650 \
  -subj "$SUBJ_BASE/CN=CA Root $NAME" \
  -out "ca_root_${NAME}.crt"

echo "[2/6] CA intermedia"
openssl genrsa -out "ca_intermediate_${NAME}.key" 4096
openssl req -new -key "ca_intermediate_${NAME}.key" \
  -subj "$SUBJ_BASE/CN=CA Intermediate $NAME" \
  -out "ca_intermediate_${NAME}.csr"
openssl x509 -req -in "ca_intermediate_${NAME}.csr" \
  -CA "ca_root_${NAME}.crt" -CAkey "ca_root_${NAME}.key" \
  -CAcreateserial -out "ca_intermediate_${NAME}.crt" \
  -days 1825 -sha256 \
  -extfile <(printf "basicConstraints=critical,CA:TRUE,pathlen:0\nkeyUsage=critical,keyCertSign,cRLSign\n")

echo "[3/6] Certificado de servidor"
openssl genrsa -out "certificado_${NAME}.key" 2048
openssl req -new -key "certificado_${NAME}.key" \
  -subj "$SUBJ_BASE/CN=localhost" \
  -out "certificado_${NAME}.csr"

cat > "san_${NAME}.ext" <<EOF
subjectAltName=DNS:localhost,DNS:*.local,IP:127.0.0.1,IP:192.168.10.50
extendedKeyUsage=serverAuth
keyUsage=digitalSignature,keyEncipherment
EOF

openssl x509 -req -in "certificado_${NAME}.csr" \
  -CA "ca_intermediate_${NAME}.crt" -CAkey "ca_intermediate_${NAME}.key" \
  -CAcreateserial -out "certificado_${NAME}.crt" \
  -days 825 -sha256 -extfile "san_${NAME}.ext"

echo "[4/6] Cadena para el servidor"
cat "certificado_${NAME}.crt" "ca_intermediate_${NAME}.crt" > "server_chain_${NAME}.crt"

echo "[5/6] Verificación"
openssl verify -CAfile "ca_root_${NAME}.crt" \
  -untrusted "ca_intermediate_${NAME}.crt" "certificado_${NAME}.crt"

echo "[6/6] Listo"
echo "Certificados en: $(pwd)"
echo "Recuerda NO subir los ficheros *.key al repositorio."
