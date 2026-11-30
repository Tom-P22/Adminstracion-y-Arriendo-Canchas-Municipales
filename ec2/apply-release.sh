#!/usr/bin/env bash
set -euo pipefail

release_tag=$1
if [[ ! "$release_tag" =~ ^[0-9]+-[0-9]+$ ]]; then
    echo 'Etiqueta de despliegue inválida.' >&2
    exit 1
fi

env_file=${2:-"$HOME/aacm/.env"}
release="$(cd "$(dirname "$0")/.." && pwd)"
export AACM_IMAGE_TAG="$release_tag"
compose=(docker compose --env-file "$env_file" -f "$release/compose.ec2.yaml")

"${compose[@]}" config --quiet
if ! "${compose[@]}" up -d --no-build --pull never --wait --wait-timeout 360; then
    "${compose[@]}" ps -a
    exit 1
fi

gateway=http://127.0.0.1:8080
public_paths=(
    /api/v1/canchas/catalogo
    /api/v1/inventario/catalogo
    /api/v1/usuarios/noticias
)
protected_paths=(
    /api/v1/canchas
    /api/v1/reservas/administracion
    /api/v1/usuarios/noticias/administracion
)
deadline=$((SECONDS + 180))
while (( SECONDS < deadline )); do
    unavailable=()
    for path in "${public_paths[@]}"; do
        status=$(curl -s --max-time 5 -o /dev/null -w '%{http_code}' "$gateway$path") || status=000
        if [[ "$status" != 200 ]]; then
            unavailable+=("$path (HTTP $status)")
        fi
    done
    if (( ${#unavailable[@]} == 0 )); then
        for path in "${protected_paths[@]}"; do
            status=$(curl -s --max-time 5 -o /dev/null -w '%{http_code}' "$gateway$path") || status=000
            if [[ "$status" != 401 ]]; then
                echo "$path devolvió HTTP $status. Se esperaba HTTP 401." >&2
                exit 1
            fi
        done
        "${compose[@]}" ps
        echo "Catálogos públicos, noticias y rutas protegidas verificados."
        exit 0
    fi
    sleep 5
done

"${compose[@]}" ps -a
printf 'Ruta pública sin respuesta HTTP 200: %s\n' "${unavailable[@]}" >&2
exit 1
