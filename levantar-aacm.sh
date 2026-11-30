#!/usr/bin/env bash
set -euo pipefail

fail() { printf 'Error: %s\n' "$*" >&2; exit 1; }

case "${1:-}" in
    "") download_only=false ;;
    --solo-descargar) download_only=true ;;
    *) fail "Uso: bash levantar-aacm.sh [--solo-descargar]" ;;
esac
(( $# <= 1 )) || fail "Uso: bash levantar-aacm.sh [--solo-descargar]"

export AACM_IMAGE_TAG=presentacion
export AACM_PORT="${AACM_PORT:-18090}"
[[ "$AACM_PORT" =~ ^[1-9][0-9]{0,4}$ ]] && (( AACM_PORT <= 65535 )) ||
    fail "AACM_PORT debe ser un puerto entre 1 y 65535."
export AACM_ORIGIN="${AACM_ORIGIN:-http://127.0.0.1:$AACM_PORT}"

command -v git >/dev/null || fail "Instala Git. En Windows usa Git Bash."
if ! $download_only; then
    command -v curl >/dev/null || fail "Instala curl."
    docker compose version || fail "Instala Docker con Docker Compose v2."
    docker info >/dev/null || fail "Inicia Docker y comprueba el acceso."
fi

umask 077
mkdir -p "${AACM_DIR:-aacm-presentacion}"
cd "${AACM_DIR:-aacm-presentacion}"
mkdir -p sources

checkout() {
    local target=$1 repo=$2 revision=$3
    local url="https://github.com/$repo.git"
    if [[ ! -e "$target" ]]; then
        git init -q "$target"
        git -C "$target" remote add origin "$url"
    fi
    [[ -d "$target/.git" ]] || fail "$target existe y no es un repositorio."
    [[ "$(git -C "$target" remote get-url origin)" == "$url" ]] ||
        fail "Origen inesperado en $target."
    [[ -z "$(git -C "$target" status --porcelain)" ]] ||
        fail "Hay cambios locales en $target. Usa AACM_DIR para otra copia."

    if ! git -C "$target" cat-file -e "$revision^{commit}" 2>/dev/null; then
        printf 'Descargando %s\n' "$repo"
        git -C "$target" fetch --depth 1 origin "$revision" ||
            fail "No se pudo descargar $repo. Comprueba tu acceso a GitHub."
    fi
    git -C "$target" checkout --quiet --detach "$revision"
}

infra=sources/infra
checkout "$infra" Tom-P22/Adminstracion-y-Arriendo-Canchas-Municipales \
    1250f606a674e7c0993a04ab8c7cba56d982536d
checkout sources/frontend Tom-P22/AACM-FrontEnd \
    ffd270341be55165709353fa944c12eaf9073134

services=()
while read -r service repo revision || [[ -n "$service" ]]; do
    [[ -n "$service" && "$service" != \#* ]] || continue
    revision=${revision%$'\r'}
    [[ "$service" =~ ^[a-z0-9-]+$ && "$repo" =~ ^[a-zA-Z0-9._-]+/[a-zA-Z0-9._-]+$ &&
       "$revision" =~ ^[a-f0-9]{40}$ ]] || fail "Entrada invalida en ec2/images.txt."
    checkout "sources/$service" "$repo" "$revision"
    services+=("$service")
done < "$infra/ec2/images.txt"

if $download_only; then
    printf 'Codigo descargado en %s/sources\n' "$PWD"
    exit 0
fi

mkdir -p deploy
override=deploy/compose.presentacion.yaml
{
    printf 'services:\n'
    for service in "${services[@]}"; do
        # Las rutas build son relativas al Compose base, en sources/infra.
        printf '  %s:\n    build: ../%s\n' "$service" "$service"
        case "$service" in
            gateway) printf '    ports: !reset []\n' ;;
            ms-pagos) printf '    environment:\n      WEBPAY_TEST_ORIGIN: ${AACM_ORIGIN}\n' ;;
        esac
    done
    cat <<'YAML'
  phpmyadmin:
    image: phpmyadmin:5.2
    restart: unless-stopped
    environment:
      PMA_HOST: mysql
    ports:
      - "127.0.0.1:9013:80"
    depends_on:
      mysql:
        condition: service_healthy
  frontend:
    image: aacm/frontend:${AACM_IMAGE_TAG}
    build:
      context: ../..
      dockerfile: deploy/Dockerfile.frontend
    restart: unless-stopped
    ports:
      - "127.0.0.1:${AACM_PORT}:80"
    depends_on:
      - gateway
YAML
} > "$override"

cat > deploy/Dockerfile.frontend <<'DOCKERFILE'
FROM node:24-alpine AS build
WORKDIR /app
COPY sources/frontend/package*.json ./
RUN npm ci
COPY sources/frontend/index.html sources/frontend/vite.config.js ./
COPY sources/frontend/public ./public
COPY sources/frontend/src ./src
RUN npm run build:api

FROM nginx:alpine
COPY deploy/nginx.conf /etc/nginx/conf.d/default.conf
COPY --from=build /app/dist/ /usr/share/nginx/html/
DOCKERFILE

cat > deploy/Dockerfile.frontend.dockerignore <<'IGNORE'
**
!sources/
!sources/frontend/
!sources/frontend/package.json
!sources/frontend/package-lock.json
!sources/frontend/index.html
!sources/frontend/vite.config.js
!sources/frontend/public/
!sources/frontend/public/**
!sources/frontend/src/
!sources/frontend/src/**
!deploy/
!deploy/nginx.conf
IGNORE

cat > deploy/nginx.conf <<'NGINX'
server {
    listen 80;
    root /usr/share/nginx/html;
    resolver 127.0.0.11 valid=10s ipv6=off;

    location ~ ^/(api/|swagger-ui(?:/|\.html$)|v3/api-docs(?:/|$)) {
        set $gateway gateway:8080;
        proxy_pass http://$gateway$request_uri;
        proxy_set_header Host $http_host;
        proxy_set_header X-Forwarded-Proto $scheme;
        client_max_body_size 10m;
    }

    location / {
        try_files $uri $uri/ /index.html;
    }
}
NGINX

env_file=deploy/aacm.env
if [[ ! -f "$env_file" ]]; then
    command -v openssl >/dev/null || fail "Instala OpenSSL."
    {
        for key in MYSQL_ROOT_PASSWORD MYSQL_APP_PASSWORD JWT_SECRET \
            AUTH_USUARIOS_SECRET PAGOS_RESERVAS_SECRET; do
            value=$(openssl rand -hex 32)
            printf '%s=%s\n' "$key" "$value"
        done
    } > "$env_file.tmp"
    mv "$env_file.tmp" "$env_file"
fi

compose=(docker compose -p aacm-presentacion --env-file "$env_file"
    -f "$infra/compose.ec2.yaml" -f "$override")

"${compose[@]}" config --quiet
for image in mysql:8.4 phpmyadmin:5.2; do
    if ! docker image inspect "$image" >/dev/null 2>&1; then
        docker pull "$image"
    fi
done
"${compose[@]}" --parallel "${AACM_BUILD_JOBS:-2}" build

if ! "${compose[@]}" up -d --no-build --pull never --wait --wait-timeout 360; then
    "${compose[@]}" ps -a
    fail "Revisa el estado de los contenedores."
fi

url="http://127.0.0.1:$AACM_PORT"
status() {
    local code
    code=$(curl -s --max-time 5 -o /dev/null -w '%{http_code}' "$url$1") || code=000
    printf '%s' "$code"
}

checks=(
    "200 /productos"
    "200 /api/v1/canchas/catalogo"
    "200 /api/v1/inventario/catalogo"
    "200 /api/v1/pagos/webpay/tarifa"
    "401 /api/v1/reservas/administracion"
)

deadline=$((SECONDS + 240))
while (( SECONDS < deadline )); do
    pending=()
    for check in "${checks[@]}"; do
        read -r expected path <<< "$check"
        actual=$(status "$path")
        if [[ "$actual" != "$expected" ]]; then
            pending+=("$path: HTTP $actual, esperado $expected")
        fi
    done
    if (( ${#pending[@]} == 0 )); then
        "${compose[@]}" ps
        printf '\nAACM: %s/productos\nSwagger: %s/swagger-ui.html\n' "$url" "$url"
        printf 'phpMyAdmin: http://127.0.0.1:9013\nUsuario: aacm_app · Contraseña: MYSQL_APP_PASSWORD en %s/%s\n' "$PWD" "$env_file"
        exit 0
    fi
    sleep 5
done

"${compose[@]}" ps -a
printf '%s\n' "${pending[@]}" >&2
fail "El frontend y las rutas de control no respondieron como se esperaba."
