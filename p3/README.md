# P3 — HTTPS con CA propia

Granja web con **TLS** usando una cadena de certificación propia:

```
CA raíz  →  CA intermedia  →  certificado de servidor
```

Se despliegan dos variantes, Apache y Nginx, ambas con HTTPS en el puerto 443
del contenedor y mapeadas a `8080`–`8089` en el host.

## Certificados

En el repositorio solo se incluyen los certificados públicos (`.crt`) y las
CSR. **Las claves privadas no se versionan**. Para regenerar la cadena:

```bash
chmod +x ../scripts/generate-certs.sh
../scripts/generate-certs.sh P3-andreshurtado-certificados andreshurtado
```

El script genera:

- `ca_root_andreshurtado.{key,crt}`
- `ca_intermediate_andreshurtado.{key,csr,crt}`
- `certificado_andreshurtado.{key,csr,crt}` con SAN para `localhost`,
  `*.local`, `127.0.0.1` y `192.168.10.50`
- `server_chain_andreshurtado.crt`

## Arranque

```bash
docker compose up -d --build
curl -k https://localhost:8080/
```

Para que el navegador confíe en el certificado, importa
`ca_root_andreshurtado.crt` como autoridad de confianza.

## Configuración

- Apache: `P3-andreshurtado-apache/andreshurtado-apache-ssl.conf`
- Nginx: `P3-andreshurtado-nginx/andreshurtado-nginx-ssl.conf`

Ambos montan `P3-andreshurtado-certificados/` en el contenedor y usan la cadena
`server_chain` para enviar también el certificado intermedio.
