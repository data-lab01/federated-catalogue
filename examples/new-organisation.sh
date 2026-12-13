#!/usr/bin/env bash
# Creates the reference model for another university or company from the UMU model.
# Built by Robert Bakyayita.
#
#   examples/new-organisation.sh --slug acme --short ACME \
#       --name "Acme University" --domain acme.ac.ke [--force]
#
#   --slug     lower-case identifier: folder, Spring profile, realm, Helm names (a-z, 0-9, -)
#   --short    short name shown in the portal, e.g. "ACME Federated Catalogue"
#   --name     full legal name of the organisation
#   --domain   the organisation's web domain; its DID becomes did:web:<domain>
#
# Writes:
#   examples/<slug>/                                   data, accounts, tests, deployment model
#   fc-demo-portal/src/main/resources/application-<slug>.yml   portal branding profile
#
# Everything is copied from examples/umu and rewritten; UMU's own files are not changed.
# Place names and descriptions inside the sample records are reported for manual review.
set -euo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO="$(cd "$HERE/.." && pwd)"
SRC="$HERE/umu"
SLUG="" SHORT="" NAME="" DOMAIN="" FORCE=0

while [ $# -gt 0 ]; do
  case "$1" in
    --slug) SLUG="$2"; shift 2 ;;
    --short) SHORT="$2"; shift 2 ;;
    --name) NAME="$2"; shift 2 ;;
    --domain) DOMAIN="$2"; shift 2 ;;
    --force) FORCE=1; shift ;;
    -h|--help) sed -n '2,19p' "$0"; exit 0 ;;
    *) echo "unknown option: $1" >&2; exit 2 ;;
  esac
done

die() { printf 'ERROR: %s\n' "$*" >&2; exit 1; }
[ -n "$SLUG" ] && [ -n "$SHORT" ] && [ -n "$NAME" ] && [ -n "$DOMAIN" ] \
  || die "all of --slug, --short, --name and --domain are required (see --help)"
[[ "$SLUG" =~ ^[a-z][a-z0-9-]{1,30}$ ]] || die "--slug must be lower-case letters, digits and '-' (e.g. acme)"
[ "$SLUG" != "umu" ] || die "--slug umu is the source model"
[[ "$DOMAIN" =~ ^[a-z0-9]([a-z0-9-]*[a-z0-9])?(\.[a-z0-9]([a-z0-9-]*[a-z0-9])?)+$ ]] \
  || die "--domain must be a lower-case domain name such as acme.ac.ke"
[[ "$SHORT" =~ ^[A-Za-z0-9][A-Za-z0-9\ \&.-]{0,30}$ ]] || die "--short must be a short plain name"
[[ "$NAME" != *'"'* && "$NAME" != *'\'* ]] || die "--name must not contain quotes or backslashes"
command -v python3 >/dev/null || die "python3 is required"
command -v jq >/dev/null || die "jq is required"

DEST="$HERE/$SLUG"
PROFILE="$REPO/fc-demo-portal/src/main/resources/application-$SLUG.yml"
if [ -e "$DEST" ] || [ -e "$PROFILE" ]; then
  [ "$FORCE" = 1 ] || die "examples/$SLUG or application-$SLUG.yml exists; use --force to overwrite"
  rm -rf "$DEST" "$PROFILE"
fi

echo "Creating the $SHORT model ($NAME, did:web:$DOMAIN) in examples/$SLUG"

# Copy, without generated output or the generated realm (rebuilt below).
mkdir -p "$DEST"
(cd "$SRC" && tar cf - --exclude='tests/reports' --exclude='deployment/umu-realm.json' .) | (cd "$DEST" && tar xf -)
cp "$REPO/fc-demo-portal/src/main/resources/application-umu.yml" "$PROFILE"

# Rewrite identifiers in file contents and names. Order matters: the most specific first.
python3 - "$DEST" "$PROFILE" "$SLUG" "$SHORT" "$NAME" "$DOMAIN" <<'PY'
import os, re, sys
dest, profile, slug, short, name, domain = sys.argv[1:]
rules = [
    (re.compile(r'did:web:umu\.ac\.ug'), f'did:web:{domain}'),
    (re.compile(r'umu\.ac\.ug'), domain),
    (re.compile(r'Uganda Martyrs University'), name),
    (re.compile(r'(?<![A-Za-z])UMU(?![A-Za-z])'), short),
    (re.compile(r'(?<![A-Za-z])umu(?![A-Za-z])'), slug),
]
def rewrite(text):
    for pattern, value in rules:
        text = pattern.sub(lambda _m, v=value: v, text)
    return text

paths = [profile]
for root, _dirs, files in os.walk(dest):
    paths += [os.path.join(root, f) for f in files]
for path in paths:
    with open(path, encoding='utf-8') as fh:
        original = fh.read()
    updated = rewrite(original)
    if updated != original:
        with open(path, 'w', encoding='utf-8') as fh:
            fh.write(updated)
    new_name = rewrite(os.path.basename(path))
    if new_name != os.path.basename(path):
        os.rename(path, os.path.join(os.path.dirname(path), new_name))
PY

# Branding: neutral placeholder palette, generic wording, organisation name in the footer.
python3 - "$PROFILE" "$SHORT" "$NAME" <<'PY'
import re, sys
path, short, name = sys.argv[1:]
text = open(path, encoding='utf-8').read()
def setting(key, value):
    global text
    text = re.sub(rf'(?m)^(\s*{key}:).*$', lambda m: f'{m.group(1)} {value}', text)
setting('primary-colour', '"#1F3A5F"   # placeholder')
setting('accent-colour', '"#2E8B57"    # placeholder')
setting('tagline', f'Sign in with your {short} account to discover and publish services, data and records.')
setting('footer-text', name)
text = re.sub(r'(?m)^# PLACEHOLDER PALETTE:.*$', '# PLACEHOLDER PALETTE: replace the colours below with the official brand values.', text)
open(path, 'w', encoding='utf-8').write(text)
PY

# Every record must still be valid JSON.
for f in "$DEST"/credentials/*.json; do
  jq empty "$f" 2>/dev/null || die "invalid JSON after rewrite: $f"
done

# Regenerate the production realm for the new portal host.
"$DEST/deployment/build-realm.sh" "catalogue.$DOMAIN" >/dev/null
chmod +x "$DEST"/*.sh "$DEST"/tests/*.sh "$DEST"/deployment/*.sh

echo
echo "Done. Review before use:"
echo "  - Organisation-specific content copied from UMU (campuses, units, programmes, places):"
grep -rnoE "Nkozi|Rubaga|Kampala|Uganda|Martyrs|Ugandan" "$DEST" "$PROFILE" 2>/dev/null \
  | awk -F: '{print "      " $1}' | sed "s#$REPO/##" | sort | uniq -c | sed 's/^/  /' || true
cat <<EOF
  - Colours in fc-demo-portal/src/main/resources/application-$SLUG.yml are placeholders.
  - Host names in examples/$SLUG/deployment/values-$SLUG.yaml are proposals (catalogue.$DOMAIN).

Run it locally:
  echo "PORTAL_PROFILE=$SLUG" >> docker/local.env
  examples/$SLUG/start-local.sh --rebuild      # the profile is packaged into the portal
Guide: docs/adapting-to-another-organisation.md
EOF
