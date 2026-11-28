#!/usr/bin/env bash
set -euo pipefail

release="$(cd "$(dirname "$0")/.." && pwd)"
tag="$(cat "$release/BUILD_TAG")"
if [[ ! "$tag" =~ ^[0-9]+-[0-9]+$ ]]; then
    echo 'Etiqueta de despliegue inválida.' >&2
    exit 1
fi

while read -r service revision; do
    if [[ ! "$service" =~ ^[a-z0-9-]+$ || ! "$revision" =~ ^[0-9a-f]{40}$ ]]; then
        echo 'El manifiesto de fuentes contiene una entrada inválida.' >&2
        exit 1
    fi
    docker build --platform linux/amd64 --tag "aacm/$service:$tag" "$release/sources/$service"
done < "$release/SOURCE_REVISIONS"

if ! docker image inspect mysql:8.4 > /dev/null 2>&1; then
    docker pull --platform linux/amd64 mysql:8.4
fi

bash "$release/ec2/apply-release.sh" "$tag"
