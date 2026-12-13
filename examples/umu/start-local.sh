#!/usr/bin/env bash
# Starts the complete UMU Federated Catalogue on this machine and loads the UMU records.
# Built by Robert Bakyayita.
#
#   ./start-local.sh            start (builds the JARs the first time), then seed
#   ./start-local.sh --rebuild  rebuild the JARs from source first (after code changes)
#   ./start-local.sh --no-seed  start only
#   ./start-local.sh --stop     stop the stack (data is kept)
#
# Everything runs locally in Docker; nothing is published online.
set -euo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO="$(cd "$HERE/../.." && pwd)"
DOCKER_DIR="$REPO/docker"

REBUILD=0; SEED=1; STOP=0
for arg in "$@"; do
  case "$arg" in
    --rebuild) REBUILD=1 ;;
    --no-seed) SEED=0 ;;
    --stop) STOP=1 ;;
    -h|--help) sed -n '2,10p' "$0"; exit 0 ;;
    *) echo "unknown option: $arg" >&2; exit 2 ;;
  esac
done

say() { printf '\n== %s\n' "$*"; }
die() { printf 'ERROR: %s\n' "$*" >&2; exit 1; }

compose() {
  local files=(--env-file dev.env)
  [ -f "$DOCKER_DIR/local.env" ] && files+=(--env-file local.env)
  (cd "$DOCKER_DIR" && docker compose "${files[@]}" "$@")
}

docker info >/dev/null 2>&1 || die "Docker is not running: start Docker Desktop first"

if [ "$STOP" = 1 ]; then
  say "Stopping the stack (volumes and data are kept)"
  compose stop
  exit 0
fi

for tool in curl jq mvn; do command -v "$tool" >/dev/null || die "$tool is required"; done

grep -qE '^[0-9.]+[[:space:]]+key-server' /etc/hosts \
  || echo "WARNING: add '127.0.0.1 key-server' to /etc/hosts, or browser sign-in will not reach Keycloak"

env_value() { # file, key
  [ -f "$1" ] && grep -E "^$2=" "$1" | tail -1 | cut -d= -f2- || true
}
setting() { # key, default: local.env wins over dev.env
  local v; v="$(env_value "$DOCKER_DIR/local.env" "$1")"
  [ -n "$v" ] || v="$(env_value "$DOCKER_DIR/dev.env" "$1")"
  echo "${v:-$2}"
}

# First run: the realm files carry no client secret, so Keycloak generates one on import.
# Start Keycloak, read that secret with the (development) Keycloak administrator, and keep it in
# docker/local.env, which git ignores.
fetch_client_secret() {
  local realm admin_user admin_pass token client_id value
  realm="$(setting KEYCLOAK_REALM federated-catalogue-realm)"
  admin_user="$(setting KEYCLOAK_ADMIN admin)"
  admin_pass="$(setting KEYCLOAK_ADMIN_PASSWORD admin)"
  say "First run: reading the client secret Keycloak generated"
  compose up -d keycloak
  printf 'waiting for Keycloak realm '
  for _ in $(seq 1 100); do
    curl -sf "http://localhost:8090/realms/$realm" >/dev/null 2>&1 && break
    printf '.'; sleep 3
  done
  echo
  token="$(curl -s http://localhost:8090/realms/master/protocol/openid-connect/token \
    -d grant_type=password -d client_id=admin-cli \
    --data-urlencode "username=$admin_user" --data-urlencode "password=$admin_pass" | jq -r '.access_token // empty')"
  [ -n "$token" ] || die "cannot sign in to Keycloak as $admin_user; check KEYCLOAK_ADMIN_PASSWORD"
  client_id="$(curl -s -H "Authorization: Bearer $token" \
    "http://localhost:8090/admin/realms/$realm/clients?clientId=federated-catalogue" | jq -r '.[0].id // empty')"
  [ -n "$client_id" ] || die "client federated-catalogue not found in realm $realm"
  value="$(curl -s -H "Authorization: Bearer $token" \
    "http://localhost:8090/admin/realms/$realm/clients/$client_id/client-secret" | jq -r '.value // empty')"
  [ -n "$value" ] || die "Keycloak returned no client secret"
  (
    umask 077
    touch "$DOCKER_DIR/local.env"
    { grep -vE '^FC_CLIENT_SECRET=' "$DOCKER_DIR/local.env" || true; echo "FC_CLIENT_SECRET=$value"; } \
      > "$DOCKER_DIR/local.env.tmp"
    mv "$DOCKER_DIR/local.env.tmp" "$DOCKER_DIR/local.env"
  )
  echo "saved FC_CLIENT_SECRET to docker/local.env (git-ignored)"
}

case "$(env_value "$DOCKER_DIR/local.env" FC_CLIENT_SECRET)" in
  ""|CHANGE_ME) fetch_client_secret ;;
esac

server_jar=$(ls "$REPO"/fc-service-server/target/fc-service-server-*.jar 2>/dev/null | head -1 || true)
portal_jar=$(ls "$REPO"/fc-demo-portal/target/fc-demo-portal-*.jar 2>/dev/null | head -1 || true)
if [ "$REBUILD" = 1 ] || [ -z "$server_jar" ] || [ -z "$portal_jar" ]; then
  say "Building the API and portal from source"
  (cd "$REPO" && mvn -q clean package -pl fc-service-server,fc-demo-portal -am -DskipTests -Dcheckstyle.skip)
fi

say "Starting containers"
compose up -d --build

wait_for() { # name, command
  local name="$1"; shift
  printf 'waiting for %s ' "$name"
  for _ in $(seq 1 100); do
    if "$@" >/dev/null 2>&1; then echo "ok"; return 0; fi
    printf '.'; sleep 3
  done
  echo; die "$name did not become ready (see: docker compose logs)"
}
api_up() { [ "$(curl -s http://localhost:8087/actuator/health | jq -r .status)" = "UP" ]; }
wait_for "Keycloak" curl -sf http://localhost:8090/realms/federated-catalogue-realm
wait_for "catalogue API" api_up
wait_for "portal" curl -sf http://localhost:8000/branding

if [ "$SEED" = 1 ]; then
  say "Loading UMU participant, accounts and records (safe to repeat)"
  "$HERE/seed.sh" | tail -4
fi

cat <<'EOF'

UMU Federated Catalogue is running locally.

  Portal     http://localhost:8000
  API        http://localhost:8087
  Keycloak   http://localhost:8090/admin   (admin / admin)

  UMU accounts (password Umu-Local-2026!):
    ict.director@umu.ac.ug.invalid       registrar@umu.ac.ug.invalid
    identity.officer@umu.ac.ug.invalid   librarian@umu.ac.ug.invalid
    research.director@umu.ac.ug.invalid  quality.assurance@umu.ac.ug.invalid
    student@umu.ac.ug.invalid
  Catalogue operator: fc-ca-test / CHANGE_ME_dev_only1

  Test the access rules:  examples/umu/tests/run.sh
  Stop:                   examples/umu/start-local.sh --stop
EOF
