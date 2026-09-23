# Federated Catalogue — Local Fork Setup Guide

A complete, reproducible guide to running the **Eclipse XFSC Federated Catalogue** from a forked repo on Docker Compose.

Everything needed to go from `git clone` to a working portal login is contained in this file: environment values, port remaps, the three known startup fixes, Keycloak client and user setup, and a full troubleshooting matrix.

The example end-user is `robert`.

> ⚠️ **Not a deployment guide.** The Docker Compose stack is a developer tool. For a supported deployment, use the Helm chart in `deployment/helm/fc-service/`.

---

## Table of Contents

- [Architecture / Port Map](#architecture--port-map)
- [Prerequisites](#prerequisites)
- [Clone Your Fork](#clone-your-fork)
- [Environment Configuration (dev.env)](#environment-configuration-devenv)
- [Required edits in docker-compose.yml](#required-edits-in-docker-composeyml)
- [Bring Up the Stack](#bring-up-the-stack)
- [Fix the Logback Crash (both services)](#fix-the-logback-crash-both-services)
- [Fix the Keycloak Realm Import](#fix-the-keycloak-realm-import)
- [Fix the OIDC Issuer](#fix-the-oidc-issuer)
- [Keycloak: Client Setup](#keycloak-client-setup)
- [Keycloak: Create the End-User](#keycloak-create-the-end-user)
- [Log In to the Portal](#log-in-to-the-portal)
- [Troubleshooting](#troubleshooting)
- [Summary of Fixes](#summary-of-fixes)
- [Credentials Reference](#credentials-reference-local-dev-only)

---

## Architecture / Port Map

| Service | Container name | Host URL / port | Container port | Notes |
|---|---|---|---|---|
| Demo Portal | `demo-portal` | http://localhost:**8000** | 8088 | Browser entry point |
| FC Server API | `fc-server` | http://localhost:**8087** | 8081 | `/actuator/health` |
| Keycloak | `key-server` | http://key-server:**8090** | 8080 | Admin console + OIDC issuer |
| PostgreSQL | `fc-postgres` | localhost:**5433** | 5432 | Remapped from 5432 |
| Neo4j | `neo4j` | http://localhost:7474, bolt 7687 | 7474, 7687 | |
| Fuseki | `fuseki` | http://localhost:**3330** | 3030 | SPARQL backend |
| NATS | `xfsc-fc-nats-1` | 4222, 8222 | 4222, 8222 | |
| WireMock | `compliance-mock` | http://localhost:8089 | 8080 | Mock GXDCH |
| did-server | `did-server` | (internal only) | 80 | nginx |

**Golden rule:** services talking to each other **inside** the Docker network use container names and container ports (`postgres:5432`, `key-server:8080`, `fc-server:8081`). Only the browser and host-side tools use the remapped ports.

If a host port collides with something on your machine, remap the **host** side only — never the container side.

### Ports used by this fork

| Host port | Container | Mapped to |
|---|---|---|
| **8000** | demo-portal | 8088 |
| **8087** | fc-server | 8081 |
| **8090** | key-server | 8080 |
| **5433** | fc-postgres | 5432 |
| 7474 | neo4j | 7474 |
| 7687 | neo4j | 7687 |
| **3330** | fuseki | 3030 |
| 4222 | nats | 4222 |
| 8222 | nats | 8222 |
| 8089 | compliance-mock | 8080 |

---

## Prerequisites

| Tool | Notes |
|---|---|
| Docker Desktop / Docker Engine | With Compose v2 (`docker compose`, not `docker-compose`) |
| Git | Recent version |
| **Git LFS** | **Required** — the repo tracks binary assets via LFS |
| JDK | Version pinned in `pom.xml` (`<java.version>`) |
| Maven | Version pinned in the project `Dockerfile` |

Install Git LFS:

```sh
# macOS
brew install git-lfs && git lfs install

# Debian/Ubuntu
sudo apt install git-lfs && git lfs install

# Fedora
sudo dnf install git-lfs && git lfs install
```

---

## Clone Your Fork

```sh
git clone https://github.com/<your-user>/federated-catalogue.git
cd federated-catalogue/docker
```

### If you cloned before installing Git LFS

You'll see:

```
fatal: ... smudge filter lfs failed
warning: Clone succeeded, but checkout failed.
```

Repair it inside the repo:

```sh
git lfs install
git lfs pull
git restore --source=HEAD :/
```

### About GHCR images

Forking does **not** grant access to `ghcr.io/eclipse-xfsc/*` images. If `docker compose up` fails with:

```
Error response from daemon: error from registry: denied
```

…you must **build locally** from source.

---

## Environment Configuration (dev.env)

Create or edit `docker/dev.env`. These are the working values for this fork.

### Postgres

```sh
DB_USER=postgres
DB_PASS=postgres
DB_URL=jdbc:postgresql://postgres:5432/fed_cat
```

> **Important:** `DB_URL` uses the container name `postgres` and the container port `5432` — **not** the host-mapped `5433`. Services inside Docker never use the host port.

### Neo4j

```sh
NEO4J_USER=neo4j
NEO4J_PASSWORD=neo12345
NEO4J_URI=bolt://neo4j:7687
```

### NATS

```sh
NATS_URL=nats://nats:4222
```

### Keycloak

```sh
KEYCLOAK_ADMIN=admin
KEYCLOAK_ADMIN_PASSWORD=admin
KEYCLOAK_REALM=federated-catalogue-realm
KEYCLOAK_ADMIN_CONSOLE_URL=http://key-server:8090
KC_REALM_ENV=dev
```

> `KC_REALM_ENV` must match a folder name under `../keycloak/realms/`. Valid values: `dev`, `prod`, `staging`.

### OIDC client secret

```sh
FC_CLIENT_SECRET=<copy from the Keycloak federated-catalogue client>
```

Find it in Keycloak admin console → realm `federated-catalogue-realm` → **Clients → `federated-catalogue` → Credentials → Client secret**.

### Build contexts

```sh
FC_SERVICE_SERVER_DOCKER_CONTEXT=../
FC_DEMO_PORTAL_DOCKER_CONTEXT=../
FC_DOCKERFILE=Dockerfile
FC_SERVICE_SERVER_DOCKER_TARGET=fc-service-server
FC_DEMO_PORTAL_DOCKER_TARGET=fc-demo-portal
```

### Graph backend

```sh
GRAPH_STORE_IMPL=fuseki
```

### Verification flags (defaults)

```sh
VERIFY_SEMANTICS=true
VERIFY_VP_SIGNATURE=false
VERIFY_VC_SIGNATURE=false
ENABLED_TRUST_FRAMEWORKS=
```

### Complete `dev.env` block (copy-paste)

```sh
# --- Postgres ---
DB_USER=postgres
DB_PASS=postgres
DB_URL=jdbc:postgresql://postgres:5432/fed_cat

# --- Neo4j ---
NEO4J_USER=neo4j
NEO4J_PASSWORD=neo12345
NEO4J_URI=bolt://neo4j:7687

# --- NATS ---
NATS_URL=nats://nats:4222

# --- Keycloak ---
KEYCLOAK_ADMIN=admin
KEYCLOAK_ADMIN_PASSWORD=admin
KEYCLOAK_REALM=federated-catalogue-realm
KEYCLOAK_ADMIN_CONSOLE_URL=http://key-server:8090
KC_REALM_ENV=dev

# --- OIDC client secret (from Keycloak) ---
FC_CLIENT_SECRET=CHANGE_ME

# --- Build contexts ---
FC_SERVICE_SERVER_DOCKER_CONTEXT=../
FC_DEMO_PORTAL_DOCKER_CONTEXT=../
FC_DOCKERFILE=Dockerfile
FC_SERVICE_SERVER_DOCKER_TARGET=fc-service-server
FC_DEMO_PORTAL_DOCKER_TARGET=fc-demo-portal

# --- Graph backend ---
GRAPH_STORE_IMPL=fuseki

# --- Verification flags (defaults) ---
VERIFY_SEMANTICS=true
VERIFY_VP_SIGNATURE=false
VERIFY_VC_SIGNATURE=false
ENABLED_TRUST_FRAMEWORKS=
```

---

## Required edits in docker-compose.yml

The following must be present in `docker/docker-compose.yml`. They are the port remaps and the Logback fix.

| Service | Setting | Value |
|---|---|---|
| `postgres` | `ports` | `"5433:5432"` |
| `keycloak` | `ports` | `"8090:8080"` |
| `server` | `ports` | `"8087:8081"` |
| `server` | `environment` | `LOGGING_FILE_NAME: /tmp/federated-catalogue.log` |
| `server` | `volumes` | `- ./logs:/logs` |
| `portal` | `ports` | `"8000:8088"` |
| `portal` | `extra_hosts` | `- "key-server:host-gateway"` |
| `portal` | `environment` | `LOGGING_FILE_NAME: /tmp/federated-catalogue.log` |
| `portal` | `environment` | `SPRING_SECURITY_OAUTH2_CLIENT_PROVIDER_KEYCLOAK_ISSUER_URI: http://key-server:8090/realms/${KEYCLOAK_REALM:-federated-catalogue-realm}` |
| `portal` | `volumes` | `- ./logs:/logs` |

### Reference snippets

`server:` service (relevant lines only):

```yaml
  server:
    container_name: "fc-server"
    environment:
      LOGGING_FILE_NAME: /tmp/federated-catalogue.log
      # ... (all other env vars as upstream)
    volumes:
      - ./certs/custom-cacerts:/opt/certs/custom-cacerts:ro
      - ./trustframeworks:/app/trustframeworks-override:ro
      - ./logs:/logs
    ports:
      - "8087:8081"
```

`portal:` service (relevant lines only):

```yaml
  portal:
    container_name: "demo-portal"
    extra_hosts:
      - "key-server:host-gateway"
    environment:
      SPRING_SECURITY_OAUTH2_CLIENT_REGISTRATION_FC_CLIENT_OIDC_CLIENT_SECRET: "${FC_CLIENT_SECRET}"
      KEYCLOAK_REALM: "${KEYCLOAK_REALM:-federated-catalogue-realm}"
      SPRING_SECURITY_OAUTH2_CLIENT_PROVIDER_KEYCLOAK_ISSUER_URI: http://key-server:8090/realms/${KEYCLOAK_REALM:-federated-catalogue-realm}
      FEDERATED_CATALOGUE_BASE_URI: http://fc-server:8081
      LOGGING_FILE_NAME: /tmp/federated-catalogue.log
    volumes:
      - ./logs:/logs
    ports:
      - "8000:8088"
```

---

## Bring Up the Stack

```sh
cd federated-catalogue/docker

# 1. Create the logs directory both Spring Boot apps need
mkdir -p logs && chmod 777 logs

# 2. Build images and start the stack
docker compose --env-file dev.env up -d --build

# 3. Check status
docker compose --env-file dev.env ps
```

Target end state:

```
fc-postgres       Up (healthy)   0.0.0.0:5433->5432/tcp
neo4j             Up (healthy)   0.0.0.0:7474->7474/tcp, 7687->7687
key-server        Up             0.0.0.0:8090->8080/tcp
fc-server         Up (healthy)   0.0.0.0:8087->8081/tcp
demo-portal       Up             0.0.0.0:8000->8088/tcp
fuseki            Up (healthy)   0.0.0.0:3330->3030/tcp
xfsc-fc-nats-1    Up (healthy)   0.0.0.0:4222->4222, 8222->8222
compliance-mock   Up (healthy)   0.0.0.0:8089->8080/tcp
did-server        Up
```

If `fc-server` or `demo-portal` shows `Restarting`, see the fix sections below.

### Common lifecycle commands

```sh
# Stop everything
docker compose --env-file dev.env down

# Stop and delete volumes (full reset)
docker compose --env-file dev.env down -v

# Watch one service's logs
docker logs -f fc-server
docker logs -f demo-portal
docker logs -f key-server

# Recreate a single service
docker compose --env-file dev.env up -d --force-recreate keycloak
docker compose --env-file dev.env up -d --force-recreate server
docker compose --env-file dev.env up -d --force-recreate portal
```

---

## Fix the Logback Crash (both services)

Both `fc-server` and `demo-portal` are Spring Boot apps whose `logback-spring.xml` writes to `./logs/federated-catalogue.log`. The image never creates that directory, and `WORKDIR=/`, so Logback tries to open `/logs/federated-catalogue.log`, fails, and aborts the whole JVM.

**Symptom** (`docker logs fc-server`):

```
Caused by: java.lang.IllegalStateException: Logback configuration error detected:
ERROR ... Failed to create parent directories for [/./logs/federated-catalogue.log]
java.io.FileNotFoundException: ./logs/federated-catalogue.log (No such file or directory)
```

**Fix** — for **both** `server:` and `portal:` in `docker-compose.yml`:

```yaml
    environment:
      LOGGING_FILE_NAME: /tmp/federated-catalogue.log
    volumes:
      - ./logs:/logs
```

On the host:

```sh
mkdir -p logs && chmod 777 logs
```

Recreate:

```sh
docker compose --env-file dev.env up -d --force-recreate server portal
```

Verify:

```sh
docker logs fc-server --tail 40 2>&1 | grep -E "Started|Caused by|Logback"
docker logs demo-portal --tail 40 2>&1 | grep -E "Started|Caused by|Logback"
```

Both should print `Started ...` and no `Caused by`.

### Long-term fix for your fork

Edit the `fc-service-server` and `fc-demo-portal` Dockerfiles and add before `ENTRYPOINT`:

```dockerfile
RUN mkdir -p /logs && chmod 777 /logs
WORKDIR /
```

Then rebuild. That removes the need for the env var and the bind mount.

---

## Fix the Keycloak Realm Import

If Keycloak starts but the realm is missing:

```sh
curl http://localhost:8090/realms/federated-catalogue-realm/.well-known/openid-configuration
# → {"error":"Realm does not exist"}
```

Logs show:

```
Ignoring import file because it is not a valid file: /opt/keycloak/.../data/import/dev
Ignoring import file because it is not a valid file: /opt/keycloak/.../data/import/prod
Ignoring import file because it is not a valid file: /opt/keycloak/.../data/import/staging
```

**Cause:** Keycloak 26 does not recurse into subdirectories when importing realms. It scans `/opt/keycloak/data/import/` for `*.json` at the top level only. The upstream mount points at `keycloak/realms/`, so `fc-realm.json` is one level too deep.

**Fix:**

```sh
# Confirm the env var is set
grep KC_REALM_ENV dev.env
# want: KC_REALM_ENV=dev

# Force-recreate so the new mount takes effect
docker compose --env-file dev.env up -d --force-recreate keycloak
docker logs -f key-server
```

Watch for:

```
INFO [org.keycloak.exportimport.util.ImportUtils] Realm 'federated-catalogue-realm' imported
INFO [org.keycloak.services] KC-SERVICES0032: Import finished successfully
INFO [io.quarkus] Keycloak ... started
```

Verify:

```sh
curl -s -o /dev/null -w "%{http_code}\n" \
  http://localhost:8090/realms/federated-catalogue-realm/.well-known/openid-configuration
# want: 200
```

### Manual fallback

```sh
docker cp ../keycloak/realms/dev/fc-realm.json key-server:/tmp/fc-realm.json
docker exec key-server /opt/keycloak/bin/kcadm.sh config credentials \
  --server http://localhost:8080 --realm master \
  --user "${KEYCLOAK_ADMIN:-admin}" --password "${KEYCLOAK_ADMIN_PASSWORD:-admin}"
docker exec key-server /opt/keycloak/bin/kcadm.sh create realms -f /tmp/fc-realm.json
```

---

## Fix the OIDC Issuer

Keycloak is on host port **8090** but containers reach it on **8080**. The portal's issuer is `http://key-server:8090/...` (so the browser works), but the container can't reach 8090 internally.

**Symptom** (`docker logs demo-portal`):

```
Caused by: ... Unable to resolve Configuration with the provided Issuer of
"http://key-server:8090/realms/federated-catalogue-realm"
```

**Fix 1 — add `extra_hosts` to the `portal` service:**

```yaml
  portal:
    extra_hosts:
      - "key-server:host-gateway"
```

`host-gateway` resolves `key-server` to the Docker host inside the portal container, where 8090 is published.

**Fix 2 — set the realm Frontend URL to match:**

1. Open `http://key-server:8090/admin`
   - Username: `admin`
   - Password: `admin` (or whatever `KEYCLOAK_ADMIN_PASSWORD` is set to)
2. Realm dropdown: `master` → **`federated-catalogue-realm`**
3. **Realm settings → General → Frontend URL** = `http://key-server:8090`
4. **Save**
5. Restart Keycloak:

```sh
docker compose --env-file dev.env restart keycloak
```

Verify:

```sh
curl -s http://localhost:8090/realms/federated-catalogue-realm/.well-known/openid-configuration \
  | grep -o '"issuer":"[^"]*"'
# want: "issuer":"http://key-server:8090/realms/federated-catalogue-realm"
```

**Fix 3 — add the hosts entry (browser side):**

```sh
echo "127.0.0.1 key-server" | sudo tee -a /etc/hosts
ping -c 1 key-server   # should resolve to 127.0.0.1
```

> `/etc/hosts` takes `IP hostname` only — **no port**. The port comes from the URL the browser requests (`http://key-server:8090/...`).

---

## Keycloak: Client Setup

The realm import creates the `federated-catalogue` OIDC client. Since the portal is on host port 8000, allow that redirect.

1. Admin console: `http://key-server:8090/admin` → realm **`federated-catalogue-realm`**
2. **Clients → `federated-catalogue` → Settings**
3. **Valid redirect URIs** — add:
   ```
   http://localhost:8000/*
   ```
4. **Web origins** — add:
   ```
   http://localhost:8000
   ```
   (or just `+`)
5. **Save**

Verify the **Credentials** tab: **Client secret** must equal `FC_CLIENT_SECRET`.

```sh
grep FC_CLIENT_SECRET dev.env
```

If mismatch, copy Keycloak's secret into `dev.env` and recreate:

```sh
docker compose --env-file dev.env up -d --force-recreate server portal
```

### Do NOT recreate the client by hand

If you see a "Create client" page, **cancel**. The client already exists — it came from the realm import.

### Why "Invalid parameter: redirect_uri" happens

The imported allowlist only contains `http://localhost:8088/*` (upstream default). Your portal is on 8000, so Keycloak rejects until you add the new URI.

---

## Keycloak: Create the End-User

`admin` is the **master-realm** admin — it doesn't exist inside `federated-catalogue-realm`. Create the user in the catalogue realm.

1. Admin console → realm **`federated-catalogue-realm`**
2. **Users → Add user**
   - Username: `robert`
   - Email: `robert@example.invalid`
   - First / Last name: anything
   - **Create**
3. Open `robert` → **Credentials** tab
   - **Set password** → `REDACTED-PASSWORD`
   - **Temporary: Off** ← important
   - **Save**
4. **Role Mappings** tab → **Assign role**
   - Filter: **Filter by clients** (not realm roles)
   - Search `federated-catalogue`
   - Assign **`Ro-MU-CA`** (dev) or **`ADMIN_ALL`** (full admin)
   - **Save**

> The password `REDACTED-PASSWORD` is for local developer convenience only. Rotate before any shared or public use.

### Verify via CLI

```sh
TOKEN=$(curl -s -X POST http://localhost:8090/realms/master/protocol/openid-connect/token \
  -d "client_id=admin-cli" \
  -d "username=${KEYCLOAK_ADMIN:-admin}" \
  -d "password=${KEYCLOAK_ADMIN_PASSWORD:-admin}" \
  -d "grant_type=password" | grep -o '"access_token":"[^"]*"' | cut -d'"' -f4)

curl -s -H "Authorization: Bearer $TOKEN" \
  "http://localhost:8090/admin/realms/federated-catalogue-realm/users?max=20" \
  | grep -o '"username":"[^"]*"'
```

You should see `"username":"robert"` in the output.

---

## Log In to the Portal

1. Open **http://localhost:8000**
2. Click **Login**
3. Redirected to `http://key-server:8090/realms/federated-catalogue-realm/...`
4. Sign in:
   - **Username:** `robert`
   - **Password:** `REDACTED-PASSWORD`
5. Land back on the portal, authenticated

---

## Troubleshooting

| Symptom | Cause | Fix |
|---|---|---|
| `git-lfs: command not found` / `smudge filter lfs failed` | LFS not installed | `brew install git-lfs && git lfs install && git lfs pull && git restore --source=HEAD :/` |
| `error from registry: denied` on image pull | Fork can't pull upstream GHCR | Build locally |
| `Bind for 0.0.0.0:5432 failed` | Local Postgres on 5432 | Postgres host port → 5433 |
| `Bind for 0.0.0.0:8080 failed` | Something else on 8080 | Keycloak host port → 8090, add `extra_hosts` on portal |
| `Bind for 0.0.0.0:8088 failed` | Something else on 8088 | Portal host port → 8000, add redirect URI in Keycloak |
| `fc-server` `Restarting (1)` with Logback error | Missing `/logs` dir | `LOGGING_FILE_NAME=/tmp/...` + `./logs:/logs` mount |
| `demo-portal` `Restarting (1)` with Logback error | Same | Same fix on portal |
| `Realm does not exist` on discovery | `KC_REALM_ENV` not set / wrong mount | Set in `dev.env`, `--force-recreate keycloak` |
| `Unable to resolve Configuration with the provided Issuer` | Portal container can't reach `key-server:8090` | `extra_hosts: key-server:host-gateway` |
| `Invalid parameter: redirect_uri` | Client allowlist doesn't include portal host port | Add `http://localhost:8000/*` to Valid redirect URIs |
| `Invalid username or password` | Used master-realm admin on portal login | Create user in `federated-catalogue-realm` |
| `invalid_issuer` after login | Realm Frontend URL ≠ issuer URL | Set Frontend URL = `http://key-server:8090`, restart Keycloak |
| Jena `Content is not allowed in prolog` in logs | Overlay file is not valid RDF | Harmless — schema store falls back to bundled defaults |

### Handy diagnostic commands

```sh
# Status of everything
docker compose --env-file dev.env ps

# Watch one service
docker logs -f fc-server
docker logs -f demo-portal
docker logs -f key-server

# Is the app up?
curl -s http://localhost:8087/actuator/health
curl -s -o /dev/null -w "%{http_code}\n" http://localhost:8000

# Is Keycloak's issuer right?
curl -s http://localhost:8090/realms/federated-catalogue-realm/.well-known/openid-configuration \
  | grep -o '"issuer":"[^"]*"'

# What is on a given host port?
lsof -nP -iTCP:8080 -sTCP:LISTEN

# What env did a container actually get?
docker inspect xfsc-fc-server --format '{{range .Config.Env}}{{println .}}{{end}}' \
  | grep -iE "DB_URL|LOGGING|KEYCLOAK|NEO4J"
docker inspect xfsc-fc-server --format 'WORKDIR={{.Config.WorkingDir}}'
```

---

## Summary of Fixes

Everything changed relative to a fresh fork, and why:

| # | Change | Reason |
|---|---|---|
| 1 | Installed Git LFS | Repo tracks binary assets; checkout fails without it |
| 2 | Built images locally | Fork cannot pull `ghcr.io/eclipse-xfsc/*` images |
| 3 | `postgres` host port → 5433 | Avoids local Postgres on 5432 |
| 4 | `keycloak` host port → 8090 | Avoids local service on 8080 |
| 5 | `server` host port → 8087 | Avoids collision on 8081 |
| 6 | `portal` host port → 8000 | Avoids collision on 8088 |
| 7 | `LOGGING_FILE_NAME=/tmp/...` on `server` and `portal` | Stops JVM abort on missing `/logs` |
| 8 | `./logs:/logs` mount on `server` and `portal` | Guarantees a writable log path |
| 9 | `KC_REALM_ENV=dev` in `dev.env` | Keycloak 26 doesn't recurse into subdirectories |
| 10 | `--force-recreate keycloak` after that | Mount paths are set at container creation |
| 11 | Keycloak realm Frontend URL = `http://key-server:8090` | Makes the issuer match what the portal requests |
| 12 | `extra_hosts: key-server:host-gateway` on `portal` | Portal container must reach host-published 8090 |
| 13 | `127.0.0.1 key-server` in `/etc/hosts` | Browser must resolve `key-server` for the OIDC redirect |
| 14 | `federated-catalogue` client redirect URIs += `http://localhost:8000/*` | Portal is on 8000, not 8088 |
| 15 | Created `robert` in `federated-catalogue-realm` | `admin` is master-realm only — not a portal user |

---

## Credentials Reference (local dev only)

| Purpose | URL | Username | Password |
|---|---|---|---|
| Keycloak admin console | http://key-server:8090/admin | `admin` | `admin` (from `KEYCLOAK_ADMIN_PASSWORD`) |
| Portal login | http://localhost:8000 | `robert` | `REDACTED-PASSWORD` |
| Postgres (host) | `localhost:5433` | `postgres` | `postgres` |
| Neo4j browser | http://localhost:7474 | `neo4j` | `neo12345` |

> These credentials are for local development only. Rotate before any shared or public use.

---
## License
Licensed under the Apache License, Version 2.0. See the `NOTICE` file for copyright details.