#!/usr/bin/env bash
# Installs or upgrades the UMU Federated Catalogue on the current Kubernetes context.
# Built by Robert Bakyayita.
#
#   ./install.sh                 install or upgrade into namespace umu-catalogue
#   NAMESPACE=x RELEASE=y ./install.sh
#
# Safe to re-run: secrets are created only when missing and never overwritten, and the
# Keycloak realm is imported only on first start. Prints no secret values.
set -euo pipefail

HERE="$(cd "$(dirname "$0")" && pwd)"
REPO="$(cd "$HERE/../../.." && pwd)"
CHART="$REPO/deployment/helm/fc-service"
NAMESPACE="${NAMESPACE:-umu-catalogue}"
RELEASE="${RELEASE:-umu-catalogue}"
REALM=umu
CLIENT_ID=federated-catalogue

say() { printf '\n== %s\n' "$*"; }
die() { printf 'ERROR: %s\n' "$*" >&2; exit 1; }
for tool in kubectl helm jq openssl; do command -v "$tool" >/dev/null || die "$tool is required"; done
[ -f "$HERE/umu-realm.json" ] || die "umu-realm.json missing: run ./build-realm.sh first"

say "Target: context '$(kubectl config current-context)', namespace '$NAMESPACE', release '$RELEASE'"
if [ "${ASSUME_YES:-}" != "1" ]; then
  read -r -p "Continue? [y/N] " answer
  [ "$answer" = "y" ] || [ "$answer" = "Y" ] || die "cancelled"
fi

kubectl get namespace "$NAMESPACE" >/dev/null 2>&1 || kubectl create namespace "$NAMESPACE"
k() { kubectl -n "$NAMESPACE" "$@"; }

random() { openssl rand -base64 48 | tr -dc 'A-Za-z0-9' | head -c "$1"; }

ensure_secret() { # name, then key=value pairs
  local name="$1"; shift
  if k get secret "$name" >/dev/null 2>&1; then
    echo "secret $name: exists, kept"
    return
  fi
  local args=()
  for pair in "$@"; do args+=(--from-literal="$pair"); done
  k create secret generic "$name" "${args[@]}" >/dev/null
  echo "secret $name: created"
}

say "Secrets"
ensure_secret fc-postgres "password=$(random 32)" "postgres-password=$(random 32)"
ensure_secret umu-keycloak-admin "username=umu-bootstrap-admin" "password=$(random 32)"
# Placeholder until Keycloak has generated the real client secret (synchronised below).
ensure_secret fc-keycloak-client-secret "keycloak_client_secret=pending-$(random 16)"
k get secret umu-registry >/dev/null 2>&1 \
  || echo "WARNING: image pull secret 'umu-registry' is missing; create it with kubectl create secret docker-registry"

say "Helm release"
helm dependency build "$CHART" >/dev/null
helm upgrade --install "$RELEASE" "$CHART" -n "$NAMESPACE" \
  -f "$HERE/values-umu.yaml" \
  --set-file keycloak.realmJson="$HERE/umu-realm.json" \
  --wait=false

say "Waiting for Keycloak"
k rollout status statefulset/fc-keycloak --timeout=10m

say "Client secret"
# kcadm runs inside the Keycloak pod with the bootstrap admin from the pod's own environment,
# so no password crosses this terminal.
generated="$(k exec fc-keycloak-0 -- sh -c '
  set -e
  KCADM=/opt/keycloak/bin/kcadm.sh
  CFG=/tmp/kcadm.config
  $KCADM config credentials --config $CFG --server http://localhost:8080/auth --realm master \
    --user "$KC_BOOTSTRAP_ADMIN_USERNAME" --password "$KC_BOOTSTRAP_ADMIN_PASSWORD" >/dev/null 2>&1
  ID=$($KCADM get clients --config $CFG -r '"$REALM"' -q clientId='"$CLIENT_ID"' --fields id --format csv --noquotes)
  $KCADM get clients/$ID/client-secret --config $CFG -r '"$REALM"' --fields value --format csv --noquotes
  rm -f $CFG')"
[ -n "$generated" ] || die "could not read the client secret from Keycloak"

current="$(k get secret fc-keycloak-client-secret -o jsonpath='{.data.keycloak_client_secret}' | base64 -d)"
if [ "$current" = "$generated" ]; then
  echo "fc-keycloak-client-secret: already in step with Keycloak"
else
  k create secret generic fc-keycloak-client-secret \
    --from-literal=keycloak_client_secret="$generated" --dry-run=client -o yaml | k apply -f - >/dev/null
  echo "fc-keycloak-client-secret: updated from Keycloak; restarting API and portal"
  k rollout restart deployment/fc-service deployment/fc-demo-portal >/dev/null
fi

say "Network policies"
k apply -f "$HERE/networkpolicy.yaml"

say "Rollout"
k rollout status deployment/fc-service --timeout=10m
k rollout status deployment/fc-demo-portal --timeout=10m

cat <<EOF

Installed. Next steps (DEPLOYMENT.md, "Go-live"):
  1. Create the first catalogue administrator in realm '$REALM' with two-factor sign-in.
  2. Register UMU as a participant and publish its records (examples/umu/seed.sh).
  3. Disable the bootstrap administrator 'umu-bootstrap-admin'.
EOF
