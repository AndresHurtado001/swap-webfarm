<?php
error_reporting(E_ALL);
ini_set('display_errors', 1);


function getContainerInfo() {
    $contenedor = gethostname();

    $server_raw = $_SERVER['SERVER_SOFTWARE'] ?? '';

    if (stripos($server_raw, 'nginx') !== false) {
        $tipo = 'NGINX';
    } elseif (stripos($server_raw, 'apache') !== false) {
        $tipo = 'APACHE';
    } else {
        $tipo = 'DESCONOCIDO';
    }

    return [
        'contenedor' => $contenedor,
        'servidor' => $tipo
    ];
}

$info = getContainerInfo();

$ip = $_SERVER['SERVER_ADDR'] ?? gethostbyname($info['contenedor']);

echo "<h1>SWAP - Andrés Hurtado</h1>";

echo "<p><strong>Contenedor:</strong> {$info['contenedor']}</p>";
echo "<p><strong>Servidor:</strong> {$info['servidor']}</p>";
echo "<p><strong>IP:</strong> $ip</p>";
?>


