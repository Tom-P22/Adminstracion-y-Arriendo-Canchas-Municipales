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
deadline=$((SECONDS + 180))
while (( SECONDS < deadline )); do
    if curl -fsS --max-time 5 -o /dev/null "$gateway/api/v1/canchas/catalogo"; then
        protected_status=$(curl -sS --max-time 5 -o /dev/null -w '%{http_code}' "$gateway/api/v1/canchas")
        if [[ "$protected_status" != 401 ]]; then
            echo "La ruta protegida devolvió HTTP $protected_status. Se esperaba HTTP 401." >&2
            exit 1
        fi
        "${compose[@]}" ps
        echo "Catálogo público y autenticación de la ruta protegida verificados."
        exit 0
    fi
    sleep 5
done

"${compose[@]}" ps -a
echo "El catálogo público no respondió a tiempo." >&2
exit 1
