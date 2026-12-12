#!/usr/bin/env bash
###
# ---license-start
# fc-service
# ---
# Copyright (c) 2022 - 2026 Contributors to the Eclipse Foundation
# ---
# See the NOTICE file(s) distributed with this work for additional
# information regarding copyright ownership.
#
# This program and the accompanying materials are made available under the
# terms of the Apache License, Version 2.0 which is available at
# https://www.apache.org/licenses/LICENSE-2.0.
#
# SPDX-License-Identifier: Apache-2.0
# ---license-end
###
#
# Seeds Uganda Martyrs University (UMU) as a participant of the Federated Catalogue:
#   1. registers (or updates) the UMU participant credential -> creates its Keycloak group
#   2. creates the UMU staff and student accounts with least-privilege roles
#   3. publishes UMU's services and resources, each by the persona responsible for it
#
# Idempotent: safe to re-run. Existing participant is updated, existing accounts get their
# roles and password reset, already-published assets are reported and skipped.
#
# Usage:  ./seed.sh            (defaults target the local docker compose stack)
# Config: override any of the variables below through the environment.

set -euo pipefail

FC_URL="${FC_URL:-http://localhost:8087}"
KC_URL="${KC_URL:-http://key-server:8090}"
REALM="${REALM:-federated-catalogue-realm}"
CLIENT_ID="${CLIENT_ID:-federated-catalogue}"
# Client secret: environment, else docker/local.env (git-ignored), else docker/dev.env.
REPO_DOCKER="$(cd "$(dirname "${BASH_SOURCE[0]}")/../../docker" && pwd)"
env_value() { [ -f "$1" ] && grep -E "^$2=" "$1" | tail -1 | cut -d= -f2- || true; }
CLIENT_SECRET="${CLIENT_SECRET:-$(env_value "$REPO_DOCKER/local.env" FC_CLIENT_SECRET)}"
CLIENT_SECRET="${CLIENT_SECRET:-$(env_value "$REPO_DOCKER/dev.env" FC_CLIENT_SECRET)}"
case "$CLIENT_SECRET" in
  ""|CHANGE_ME|\*\**) echo "error: no client secret; set CLIENT_SECRET or FC_CLIENT_SECRET in docker/local.env" >&2; exit 2 ;;
esac
CATALOGUE_ADMIN_USER="${CATALOGUE_ADMIN_USER:-fc-ca-test}"          # realm-bundled catalogue admin (Ro-MU-CA)
CATALOGUE_ADMIN_PASSWORD="${CATALOGUE_ADMIN_PASSWORD:-CHANGE_ME_dev_only1}"
KC_ADMIN_USER="${KC_ADMIN_USER:-admin}"
KC_ADMIN_PASSWORD="${KC_ADMIN_PASSWORD:-admin}"
UMU_PASSWORD="${UMU_PASSWORD:-Umu-Local-2026!}"                      # local-only; change for any shared stack
EMAIL_DOMAIN="${EMAIL_DOMAIN:-umu.ac.ug.invalid}"                    # .invalid: reserved, never deliverable

PARTICIPANT_ID="did:web:umu.ac.ug"
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
CREDS="$HERE/credentials"

for tool in curl jq; do
  command -v "$tool" >/dev/null || { echo "error: $tool is required" >&2; exit 1; }
done

say()  { printf '\033[1m%s\033[0m\n' "$*"; }
ok()   { printf '  \033[32m✔\033[0m %s\n' "$*"; }
skip() { printf '  \033[33m•\033[0m %s\n' "$*"; }
die()  { printf '  \033[31m✘\033[0m %s\n' "$*" >&2; exit 1; }

user_token() {  # $1 username, $2 password
  local t
  t=$(curl -s "$KC_URL/realms/$REALM/protocol/openid-connect/token" \
        -d grant_type=password -d "client_id=$CLIENT_ID" --data-urlencode "client_secret=$CLIENT_SECRET" \
        --data-urlencode "username=$1" --data-urlencode "password=$2" | jq -r '.access_token // empty')
  [ -n "$t" ] || die "could not get a token for $1"
  printf '%s' "$t"
}

kc_admin_token() {
  local t
  t=$(curl -s "$KC_URL/realms/master/protocol/openid-connect/token" -d grant_type=password -d client_id=admin-cli \
        --data-urlencode "username=$KC_ADMIN_USER" --data-urlencode "password=$KC_ADMIN_PASSWORD" | jq -r '.access_token // empty')
  [ -n "$t" ] || die "could not get a Keycloak admin token"
  printf '%s' "$t"
}

# ---------------------------------------------------------------------------------------------
# Personas: key | first name | last name | title | catalogue roles (comma separated) | asset files
# Names are fictional. Roles follow least privilege for each university function.
# ---------------------------------------------------------------------------------------------
PERSONAS=(
  "ict.director|Grace|Nakimuli|Director of ICT Services|Ro-MU-A,ASSET_CREATE,ASSET_READ,ASSET_UPDATE,ASSET_DELETE,QUERY_EXECUTE,SCHEMA_READ|03-service-e-learning.json 07-resource-nkozi-data-centre.json 08-resource-sis-software.json"
  "identity.officer|Brian|Ssekandi|ICT Identity and Access Officer|Ro-PA-A,ASSET_READ|"
  "registrar|Agnes|Namuli|Academic Registrar|ASSET_CREATE,ASSET_READ,ASSET_UPDATE,QUERY_EXECUTE|02-service-student-information-system.json 06-service-award-verification.json 09-resource-programmes-2026-2027.json"
  "librarian|Joseph|Okello|University Librarian|ASSET_CREATE,ASSET_READ,ASSET_UPDATE|04-service-library.json"
  "research.director|Patricia|Achieng|Director of Research and Postgraduate Studies|ASSET_CREATE,ASSET_READ,ASSET_UPDATE,QUERY_EXECUTE,SCHEMA_READ|05-service-research-data-repository.json 10-resource-dataset-nkozi-field-trials-2025.json"
  "quality.assurance|Martin|Tumwine|Quality Assurance Officer|ASSET_READ,QUERY_EXECUTE,SCHEMA_READ|"
  "student|Sarah|Nabirye|Student, BSc Agriculture|ASSET_READ|"
)

say "UMU catalogue seed → $FC_URL (realm $REALM)"
ADMIN_TOKEN=$(user_token "$CATALOGUE_ADMIN_USER" "$CATALOGUE_ADMIN_PASSWORD")
KC_TOKEN=$(kc_admin_token)

# --- 1. Participant ---------------------------------------------------------------------------
say "1. Participant $PARTICIPANT_ID"
PART_ENC=$(jq -rn --arg v "$PARTICIPANT_ID" '$v|@uri')
code=$(curl -s -o /dev/null -w '%{http_code}' -H "Authorization: Bearer $ADMIN_TOKEN" "$FC_URL/participants/$PART_ENC")
if [ "$code" = 200 ]; then
  method=PUT; url="$FC_URL/participants/$PART_ENC"
else
  method=POST; url="$FC_URL/participants"
fi
resp=$(curl -s -w '\n%{http_code}' -X "$method" -H "Authorization: Bearer $ADMIN_TOKEN" \
  -H 'Content-Type: application/json' --data-binary "@$CREDS/01-participant-umu.json" "$url")
code=${resp##*$'\n'}
case "$code" in
  200|201) ok "participant $( [ "$method" = PUT ] && echo updated || echo registered )" ;;
  409) skip "participant credential unchanged" ;;
  *) die "participant $method failed ($code): ${resp%$'\n'*}" ;;
esac

# --- 2. Accounts ------------------------------------------------------------------------------
say "2. Staff and student accounts (password: \$UMU_PASSWORD)"
for p in "${PERSONAS[@]}"; do
  IFS='|' read -r key first last title roles _files <<<"$p"
  email="$key@$EMAIL_DOMAIN"
  roles_json=$(jq -cn --arg r "$roles" '$r | split(",")')
  # The catalogue API sets the Keycloak username to the email address.
  existing=$(curl -s -H "Authorization: Bearer $KC_TOKEN" \
    "$KC_URL/admin/realms/$REALM/users?username=$(jq -rn --arg v "$email" '$v|@uri')&exact=true" | jq -r '.[0].id // empty')
  if [ -z "$existing" ]; then
    body=$(jq -cn --arg p "$PARTICIPANT_ID" --arg f "$first" --arg l "$last" --arg e "$email" --argjson r "$roles_json" \
      '{participantId:$p, firstName:$f, lastName:$l, email:$e, roleIds:$r}')
    resp=$(curl -s -w '\n%{http_code}' -H "Authorization: Bearer $ADMIN_TOKEN" -H 'Content-Type: application/json' \
      -d "$body" "$FC_URL/users")
    [ "${resp##*$'\n'}" = 201 ] || die "create $email failed: ${resp%$'\n'*}"
    uid=$(jq -r .id <<<"${resp%$'\n'*}"); action=created
  else
    uid=$existing
    resp=$(curl -s -w '\n%{http_code}' -X PUT -H "Authorization: Bearer $ADMIN_TOKEN" -H 'Content-Type: application/json' \
      -d "$roles_json" "$FC_URL/users/$uid/roles")
    [ "${resp##*$'\n'}" = 200 ] || die "update roles for $email failed: ${resp%$'\n'*}"
    action="roles updated"
  fi
  # Local password + no pending actions, so the account can sign in straight away.
  curl -sf -o /dev/null -X PUT -H "Authorization: Bearer $KC_TOKEN" -H 'Content-Type: application/json' \
    "$KC_URL/admin/realms/$REALM/users/$uid/reset-password" \
    -d "$(jq -cn --arg v "$UMU_PASSWORD" '{type:"password", value:$v, temporary:false}')" || die "password for $email"
  # Keycloak treats PUT /users/{id} as a full replacement: read, merge, write back.
  profile=$(curl -sf -H "Authorization: Bearer $KC_TOKEN" "$KC_URL/admin/realms/$REALM/users/$uid") || die "read $email"
  profile=$(jq -c --arg e "$email" --arg f "$first" --arg l "$last" --arg t "$title" --arg p "$PARTICIPANT_ID" \
    '.email=$e | .firstName=$f | .lastName=$l | .emailVerified=true | .requiredActions=[]
     | .attributes=((.attributes // {}) + {participantId:[$p], jobTitle:[$t]})' <<<"$profile")
  curl -sf -o /dev/null -X PUT -H "Authorization: Bearer $KC_TOKEN" -H 'Content-Type: application/json' \
    "$KC_URL/admin/realms/$REALM/users/$uid" -d "$profile" || die "profile for $email"
  user_token "$email" "$UMU_PASSWORD" >/dev/null   # proves the account can sign in
  ok "$email ($title) — $action — $roles"
done

# --- 3. Assets --------------------------------------------------------------------------------
say "3. Services and resources (each published by its owner)"
for p in "${PERSONAS[@]}"; do
  IFS='|' read -r key _first _last title _roles files <<<"$p"
  [ -n "$files" ] || continue
  token=$(user_token "$key@$EMAIL_DOMAIN" "$UMU_PASSWORD")
  for f in $files; do
    resp=$(curl -s -w '\n%{http_code}' -H "Authorization: Bearer $token" -H 'Content-Type: application/json' \
      --data-binary "@$CREDS/$f" "$FC_URL/assets")
    code=${resp##*$'\n'}; body=${resp%$'\n'*}
    case "$code" in
      200|201) ok "$f → $(jq -r '.id // .assetId' <<<"$body")  (by $title)" ;;
      409) skip "$f already published" ;;
      *) die "$f failed ($code): $body" ;;
    esac
  done
done

say "Done. Sign in at the portal with any account above, e.g. registrar@$EMAIL_DOMAIN"
