#!/usr/bin/env bash
# Builds the UMU production Keycloak realm (umu-realm.json) from the repository's prod realm.
# Re-run it when keycloak/realms/prod/fc-realm.json changes, so UMU keeps the upstream roles,
# scopes and mappers while applying its own hardening.
#
# Usage: build-realm.sh [portal-host] [output]
#   portal-host  default catalogue.umu.ac.ug
#   output       default umu-realm.json next to this script
#
# Staging: ALLOW_PASSWORD_GRANT=1 keeps the password grant on, which seed.sh and the
# access-control suite need. Never use it for production.
#   ALLOW_PASSWORD_GRANT=1 ./build-realm.sh catalogue-staging.umu.ac.ug umu-realm-staging.json
#
# Built by Robert Bakyayita.
set -euo pipefail

HERE="$(cd "$(dirname "$0")" && pwd)"
SRC="$HERE/../../../keycloak/realms/prod/fc-realm.json"
HOST="${1:-catalogue.umu.ac.ug}"
OUT="${2:-$HERE/umu-realm.json}"
REALM=umu
DIRECT_GRANTS=false
[ "${ALLOW_PASSWORD_GRANT:-}" = "1" ] && DIRECT_GRANTS=true

command -v jq >/dev/null || { echo "jq is required" >&2; exit 1; }

# Rename the default-roles role everywhere it is referenced, then reshape the realm.
sed -e "s/default-roles-federated-catalogue-realm/default-roles-$REALM/g" \
    -e "s#/realms/federated-catalogue-realm/#/realms/$REALM/#g" \
    -e "s#/admin/federated-catalogue-realm/#/admin/$REALM/#g" "$SRC" | jq \
  --arg realm "$REALM" --arg host "$HOST" --argjson directGrants "$DIRECT_GRANTS" '
  # Fresh ids and keys on import: never carry ids, secrets or signing keys across realms.
  walk(if type == "object" then del(.id, .containerId) else . end)
  | del(.components["org.keycloak.keys.KeyProvider"])

  | .realm = $realm
  # The upstream scope carrying participant_id and the role claims is named after the old realm.
  | (.clientScopes[] | select(.name == "federated-catalogue-realm") | .name) = "catalogue-claims"
  | (.clients[] | select(.defaultClientScopes != null) | .defaultClientScopes) |= map(if . == "federated-catalogue-realm" then "catalogue-claims" else . end)
  # No custom theme ships with the catalogue; use the stock theme until UMU provides one.
  | .loginTheme = "keycloak"
  | .displayName = "Uganda Martyrs University"
  | .displayNameHtml = "<strong>Uganda Martyrs University</strong>"

  # Transport and login hardening
  | .sslRequired = "external"
  | .bruteForceProtected = true
  | .permanentLockout = false
  | .failureFactor = 5
  | .waitIncrementSeconds = 60
  | .maxFailureWaitSeconds = 900
  | .maxDeltaTimeSeconds = 43200
  | .passwordPolicy = "length(12) and upperCase(1) and lowerCase(1) and digits(1) and specialChars(1) and notUsername(undefined) and notEmail(undefined) and passwordHistory(5)"
  | .registrationAllowed = false
  | .resetPasswordAllowed = false
  | .rememberMe = false
  | .loginWithEmailAllowed = true
  | .duplicateEmailsAllowed = false

  # Sessions and tokens
  | .accessTokenLifespan = 300
  | .ssoSessionIdleTimeout = 1800
  | .ssoSessionMaxLifespan = 36000
  | .offlineSessionIdleTimeout = 2592000
  | .revokeRefreshToken = true
  | .refreshTokenMaxReuse = 0

  # Audit trail: login and admin events, kept 90 days
  | .eventsEnabled = true
  | .eventsExpiration = 7776000
  | .adminEventsEnabled = true
  | .adminEventsDetailsEnabled = false

  # Browser security headers
  | .browserSecurityHeaders.xFrameOptions = "SAMEORIGIN"
  | .browserSecurityHeaders.contentSecurityPolicy = "frame-src '\''self'\''; frame-ancestors '\''self'\''; object-src '\''none'\'';"
  | .browserSecurityHeaders.strictTransportSecurity = "max-age=31536000; includeSubDomains"

  # No people in the file: only the catalogue service account, which the server needs to
  # manage users. The first catalogue administrator is created at go-live (see DEPLOYMENT.md).
  | .users = [.users[] | select(.username == "service-account-federated-catalogue") | del(.credentials)]

  # The portal client: one host, code flow with PKCE, no password grant, secret generated
  # by Keycloak on import and read back into a Kubernetes Secret.
  | .clients = [.clients[] |
      if .clientId == "federated-catalogue" then
        del(.secret)
        | .rootUrl = "https://\($host)"
        | .baseUrl = "/"
        | .redirectUris = ["https://\($host)/*"]
        | .webOrigins = ["https://\($host)"]
        | .directAccessGrantsEnabled = $directGrants
        | .attributes["pkce.code.challenge.method"] = "S256"
        | .attributes["post.logout.redirect.uris"] = "https://\($host)/*"
      else . end]
' > "$OUT"

echo "Wrote $OUT (realm=$REALM, portal=https://$HOST, password grant=$DIRECT_GRANTS)"
