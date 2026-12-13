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
# Runs the UMU role-based access-control suite and always removes its probe records afterwards,
# even when a test fails part-way.
#
# Usage: ./run.sh [variables-file]        (default: local.env)
# Output: reports/index.html (HTML) and reports/junit.xml (for CI)

set -uo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
VARS="${1:-$HERE/local.env}"
REPORTS="$HERE/reports"
RUN_ID="run-$(date +%Y%m%d%H%M%S)"

for tool in hurl curl jq; do
  command -v "$tool" >/dev/null || { echo "error: $tool is required" >&2; exit 2; }
done

var() { grep -E "^$1=" "$VARS" | head -1 | cut -d= -f2-; }

# Client secret: environment, else the variables file, else docker/local.env (git-ignored),
# else docker/dev.env. Never committed with the suite.
DOCKER_DIR="$(cd "$HERE/../../../docker" && pwd)"
env_value() { [ -f "$1" ] && grep -E "^$2=" "$1" | tail -1 | cut -d= -f2- || true; }
SECRET="${CLIENT_SECRET:-$(var clientSecret)}"
SECRET="${SECRET:-$(env_value "$DOCKER_DIR/local.env" FC_CLIENT_SECRET)}"
SECRET="${SECRET:-$(env_value "$DOCKER_DIR/dev.env" FC_CLIENT_SECRET)}"
case "$SECRET" in
  ""|CHANGE_ME|\*\**) echo "error: no client secret; set CLIENT_SECRET or FC_CLIENT_SECRET in docker/local.env" >&2; exit 2 ;;
esac

mkdir -p "$REPORTS"
hurl --variables-file "$VARS" --variable "clientSecret=$SECRET" --variable "probeId=$RUN_ID" --test \
  --report-html "$REPORTS" --report-junit "$REPORTS/junit.xml" \
  "$HERE/access-control.hurl"
status=$?

# Cleanup: delete every probe record of this run (ICT Director holds ASSET_DELETE).
token=$(curl -s "$(var kcUrl)/realms/$(var realm)/protocol/openid-connect/token" \
  -d grant_type=password -d "client_id=$(var clientId)" --data-urlencode "client_secret=$SECRET" \
  --data-urlencode "username=ict.director@$(var emailDomain)" --data-urlencode "password=$(var accountPassword)" \
  | jq -r '.access_token // empty')
if [ -n "$token" ]; then
  left=0
  for hash in $(curl -s -H "Authorization: Bearer $token" "$(var baseUrl)/assets?limit=1000&withContent=true" \
      | jq -r '.items[] | select(((.meta.id // "") + (.content // "")) | contains("/qa-probe/")) | .meta.assetHash'); do
    curl -s -o /dev/null -X DELETE -H "Authorization: Bearer $token" "$(var baseUrl)/assets/$hash" && left=$((left + 1))
  done
  [ "$left" -gt 0 ] && echo "cleanup: removed $left probe record(s) left by a failed step"
else
  echo "warning: cleanup skipped (could not sign in as ict.director)" >&2
fi

echo "reports: $REPORTS/index.html, $REPORTS/junit.xml"
exit $status
