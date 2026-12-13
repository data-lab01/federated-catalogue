# Running the Federated Catalogue with Docker Compose

This folder runs the complete Federated Catalogue on one machine: the catalogue API, the portal,
Keycloak, PostgreSQL, the graph stores, NATS and supporting services.

> **Scope.** Docker Compose is the local development and evaluation environment. It uses
> development passwords and plain HTTP. For a deployment that other people use, use the Helm
> chart in [`deployment/helm/fc-service/`](../deployment/helm/fc-service/README.md); the
> [UMU deployment model](../examples/umu/deployment/DEPLOYMENT.md) shows a hardened configuration.

## Contents

1. [Quick start](#1-quick-start)
2. [Architecture](#2-architecture)
3. [Prerequisites](#3-prerequisites)
4. [Configuration](#4-configuration)
5. [Everyday commands](#5-everyday-commands)
6. [Sign-in and Keycloak](#6-sign-in-and-keycloak)
7. [Data and persistence](#7-data-and-persistence)
8. [Building images](#8-building-images)
9. [Troubleshooting](#9-troubleshooting)
10. [Security notes](#10-security-notes)

---

## 1. Quick start

```bash
git clone <repository-url> federated-catalogue
cd federated-catalogue

# One-time setup
echo "127.0.0.1 key-server" | sudo tee -a /etc/hosts      # browser must resolve Keycloak

# Build, start, wait for health, load the UMU reference data
examples/umu/start-local.sh
```

Then open **http://localhost:8000** and sign in, for example as `registrar@umu.ac.ug.invalid` with
password `Umu-Local-2026!` (all reference accounts are listed in
[`examples/umu/README.md`](../examples/umu/README.md#accounts)).

| Command | Effect |
|---|---|
| `examples/umu/start-local.sh` | Build the JARs if missing, start every container, wait for health, load the UMU data (safe to repeat). On the first run it also reads the client secret Keycloak generated and saves it in `docker/local.env` |
| `examples/umu/start-local.sh --rebuild` | Rebuild the JARs from source first (after code changes) |
| `examples/umu/start-local.sh --no-seed` | Start without loading the UMU data |
| `examples/umu/start-local.sh --stop` | Stop the containers; data is kept |

Prefer plain Compose? The equivalent is:

```bash
mvn -q clean package -pl fc-service-server,fc-demo-portal -am -DskipTests -Dcheckstyle.skip
cd docker
docker compose --env-file dev.env --env-file local.env up -d --build
```

---

## 2. Architecture

```
 Browser ──► Portal :8000 ──► Catalogue API :8087 ──► Fuseki :3330 (graph, default)
    │            │                   │          └───► Neo4j :7474/:7687 (alternative graph)
    │            │                   ├──────────────► PostgreSQL :5433 (metadata)
    │            │                   └──────────────► NATS :4222 (change notifications)
    └──────► Keycloak :8090 ◄────────┘   (sign-in, tokens, user management)
```

| Service | Container | Host address | Container port | Purpose |
|---|---|---|---|---|
| Portal | `demo-portal` | http://localhost:8000 | 8088 | Web interface |
| Catalogue API | `fc-server` | http://localhost:8087 | 8081 | REST API; health at `/actuator/health`, API docs at `/api/docs` |
| Keycloak | `key-server` | http://key-server:8090 | 8090 | Sign-in (OIDC) and admin console |
| Keycloak proxy | `keycloak-proxy` | http://localhost:8091 | 8091 | nginx in front of Keycloak that removes its `Content-Security-Policy` header, so Keycloak pages can be framed |
| PostgreSQL 14 | `fc-postgres` | localhost:5433 | 5432 | Catalogue metadata and Keycloak data |
| Fuseki | `fuseki` | http://localhost:3330 | 3030 | SPARQL graph store (active backend) |
| Neo4j 5 | `neo4j` | http://localhost:7474, bolt 7687 | 7474, 7687 | Alternative graph store |
| NATS (JetStream) | `xfsc-fc-nats-1` | 4222, monitor 8222 | 4222, 8222 | Asset change notifications |
| Compliance mock | `compliance-mock` | http://localhost:8089 | 8080 | WireMock stand-in for a Gaia-X compliance service |
| DID server | `did-server` | internal | 80 | Serves `did:web` documents to the API |

**Addressing rule.** Containers reach each other by service name and container port
(`postgres:5432`, `key-server:8090`, `fc-server:8081`). Only the browser and tools on your machine
use the host ports. If a host port is taken, change the host side only (see `POSTGRES_HOST_PORT`
in §4).

---

## 3. Prerequisites

| Tool | Version | Notes |
|---|---|---|
| Docker Desktop or Docker Engine | Compose v2 (`docker compose`) | Give Docker at least 8 GB of memory |
| JDK | 21 | Builds the API and portal JARs |
| Maven | 3.9+ | |
| Git LFS | any | Required: the repository stores binary assets in LFS |
| `curl`, `jq` | any | Used by the scripts |
| [Hurl](https://hurl.dev) | 4+ | Only for the API test suites |

```bash
brew install git-lfs jq hurl && git lfs install        # macOS
sudo apt install git-lfs jq && git lfs install          # Debian / Ubuntu
```

If you cloned before installing Git LFS, repair the checkout with
`git lfs install && git lfs pull && git restore --source=HEAD :/`.

---

## 4. Configuration

Configuration is read from two files, **in this order**:

| File | In git | Holds |
|---|---|---|
| `dev.env` | yes | Shared development defaults; contains **no real secrets** (`FC_CLIENT_SECRET=CHANGE_ME`) |
| `local.env` | **no** (git-ignored) | Your machine's secrets and overrides; wins over `dev.env` |

`start-local.sh` and `dev.sh` load both automatically. Keep `local.env` small: only the values you
change.

```bash
# docker/local.env (example)
FC_CLIENT_SECRET=<client secret from Keycloak, see §6>
POSTGRES_HOST_PORT=5434          # only if 5433 is taken on this machine
```

Main settings:

| Variable | Default | Meaning |
|---|---|---|
| `FC_CLIENT_SECRET` | `CHANGE_ME` | Secret of Keycloak client `federated-catalogue`; must match Keycloak (§6) |
| `KEYCLOAK_REALM` | `federated-catalogue-realm` | Realm used by the API and portal |
| `KC_REALM_ENV` | `dev` | Realm file imported on first start: `keycloak/realms/<value>/fc-realm.json` |
| `KEYCLOAK_ADMIN` / `KEYCLOAK_ADMIN_PASSWORD` | `admin` / `admin` | Keycloak bootstrap administrator |
| `POSTGRES_HOST_PORT` | `5433` | Host port for PostgreSQL |
| `GRAPH_STORE_IMPL` | `fuseki` | Graph backend at first start (`fuseki` or `neo4j`) |
| `VERIFY_SEMANTICS` | `true` | Validate credentials against schemas |
| `VERIFY_VP_SIGNATURE` / `VERIFY_VC_SIGNATURE` | `false` | Check presentation / credential signatures |
| `ENABLED_TRUST_FRAMEWORKS` | `gaia-x` | Trust frameworks enforced on upload; empty disables trust-framework validation |
| `PORTAL_PROFILE` | `umu` | Portal branding profile; empty for the neutral look |

After changing a value, recreate the affected service, e.g.
`docker compose --env-file dev.env --env-file local.env up -d server portal`.

---

## 5. Everyday commands

Run these from `docker/`. `dev.sh` wraps the common workflows and loads `local.env` when present.

```bash
alias dc='docker compose --env-file dev.env --env-file local.env'

dc ps                                   # status of every service
dc logs -f server                       # follow the API log (also: portal, keycloak)
dc up -d --force-recreate server        # recreate one service
dc stop                                 # stop, keep data
dc down                                 # remove containers, keep the database volume
dc down -v                              # full reset: also deletes the database (§7)

curl -s http://localhost:8087/actuator/health    # API health: {"status":"UP"}
```

| `dev.sh` command | Purpose |
|---|---|
| `./dev.sh build` | Build the API and portal JARs |
| `./dev.sh full -d` | Start the full stack from the local JARs |
| `./dev.sh up` | Start the **infrastructure only** (API and portal off), for running the API from your IDE |
| `./dev.sh run` | Run the API locally with Spring Boot devtools against that infrastructure |
| `./dev.sh watch` | Containerised API that restarts when the JAR changes |
| `./dev.sh strict` | Full stack with signature verification on |
| `./dev.sh down` / `./dev.sh logs` / `./dev.sh ps` | Lifecycle helpers |

---

## 6. Sign-in and Keycloak

**How it fits together.** The browser is sent to `http://key-server:8090` to sign in, and the tokens
Keycloak issues name that address as their issuer. The API and portal therefore reach Keycloak by
the same name: inside Docker `key-server` is the Keycloak container, and on your machine the
`/etc/hosts` entry `127.0.0.1 key-server` points the browser to the published port.

**Realm import.** On first start Keycloak imports `keycloak/realms/$KC_REALM_ENV/fc-realm.json`
(realm `federated-catalogue-realm`, client `federated-catalogue`, the catalogue roles and the
operator account `fc-ca-test`). Keycloak keeps its data in PostgreSQL, so later starts do not
re-import; to start over, see §7.

**Client secret.** The realm files contain no client secret, so Keycloak generates one.
`start-local.sh` copies it into `local.env` automatically on the first run. To do it by hand (for
example when using plain Compose):

1. Open http://localhost:8090/admin and sign in with the Keycloak administrator.
2. Choose realm **federated-catalogue-realm** → **Clients** → **federated-catalogue** → **Credentials**.
3. Copy **Client secret** into `docker/local.env` as `FC_CLIENT_SECRET=...`.
4. Recreate the API and portal: `dc up -d server portal`.

**Portal address.** Keycloak only returns users to approved addresses. `http://localhost:8000/*` is
approved; if you open the portal under another address (for example your network IP), add it under
**Clients → federated-catalogue → Valid redirect URIs** and **Web origins**, or you will see
*Invalid parameter: redirect_uri*.

**Accounts.**

| Account | Where | Password | Use |
|---|---|---|---|
| Keycloak administrator | http://localhost:8090/admin (realm `master`) | `admin` | Realm, client and user administration |
| `fc-ca-test` | Portal | `CHANGE_ME_dev_only1` | Catalogue operator (`Ro-MU-CA`): sees the Administration menu |
| UMU reference accounts | Portal | `Umu-Local-2026!` | Created by `examples/umu/seed.sh`; see [`examples/umu/README.md`](../examples/umu/README.md#accounts) |

The Keycloak administrator exists only in the `master` realm and cannot sign in to the portal.
Create personal accounts in realm `federated-catalogue-realm` (**Users → Add user**, set a
non-temporary password, then **Role mapping → Assign role → Filter by clients → federated-catalogue**).

---

## 7. Data and persistence

| Data | Stored in | Survives `down` | Survives `down -v` |
|---|---|---|---|
| Catalogue metadata, Keycloak realm and users | volume `xfsc-fc_fc-pgdata` | yes | **no** |
| Graph (Fuseki, Neo4j) | container file system | no | no |
| API file store | `docker/datastore/` | yes | yes |

The graph is derived data. After it is lost, rebuild it from the catalogue as a catalogue operator:

```bash
curl -X POST -H "Authorization: Bearer $TOKEN" http://localhost:8087/admin/graph/rebuild
```

**Full reset:** `dc down -v`, delete the `FC_CLIENT_SECRET` line from `local.env`, then run
`examples/umu/start-local.sh`. Keycloak re-imports the realm with a new client secret, which the
script saves again.

---

## 8. Building images

The Compose services `server` and `portal` are built from the JARs in `*/target/` by the root
[`Dockerfile.dev`](../Dockerfile.dev) (targets `fc-service-server` and `fc-demo-portal`), so a code change needs `./dev.sh build` (or
`start-local.sh --rebuild`) before the image is rebuilt.

Release images are built from source by the multi-stage [`Dockerfile`](../Dockerfile) at the
repository root, which needs no local JDK:

```bash
docker build --target fc-service-server -t fc-service-server:local .
docker build --target fc-demo-portal    -t fc-demo-portal:local .
```

Both images run as a non-root user (UID 1000). JVM options are passed through
`JAVA_TOOL_OPTIONS` (the images start with a plain `java -jar`).

Pulling `ghcr.io/eclipse-xfsc/*` images may be refused for forks (`error from registry: denied`);
build locally instead, or use the published images below.

### Published images (Docker Hub)

This fork's images are published on Docker Hub for `linux/amd64` and `linux/arm64`:

| Image | Contents |
|---|---|
| [`wamarobert/federated-catalogue-server`](https://hub.docker.com/r/wamarobert/federated-catalogue-server) | Federated Catalogue API server |
| [`wamarobert/federated-catalogue-portal`](https://hub.docker.com/r/wamarobert/federated-catalogue-portal) | Federated Catalogue portal, with the `umu` branding profile |
| [`wamarobert/federated-catalogue-fuseki`](https://hub.docker.com/r/wamarobert/federated-catalogue-fuseki) | Apache Jena Fuseki with RDF 1.2 support |

Tags: `latest`, and the short git commit the image was built from (for example `1607149`).
Pin the commit tag for anything other than a quick trial.

```bash
docker pull wamarobert/federated-catalogue-server:latest
```

For Helm, set `image.repository`, `portal.image.repository` and `fuseki.image.repository`
to these names and `tag` to a commit tag. A production installation should still copy them into
its own registry, as `examples/umu/deployment/DEPLOYMENT.md` describes.

To publish new images (maintainers, after `docker login`):

```bash
docker buildx build --platform linux/amd64,linux/arm64 --target fc-service-server \
  -t wamarobert/federated-catalogue-server:$(git rev-parse --short HEAD) --push .
```

---

## 9. Troubleshooting

| Symptom | Cause | Fix |
|---|---|---|
| `Bind for 0.0.0.0:5433 failed: port is already allocated` | Another service uses the host port | Set `POSTGRES_HOST_PORT` in `local.env`; for other services change the host side of `ports` |
| Portal shows *Invalid parameter: redirect_uri* | Portal opened under an address Keycloak does not approve | Use http://localhost:8000, or add the address to the client (§6) |
| Browser cannot open `key-server:8090` | Missing hosts entry | `echo "127.0.0.1 key-server" \| sudo tee -a /etc/hosts` |
| Sign-in returns to the portal with an error, API answers 401 | `FC_CLIENT_SECRET` does not match Keycloak | Copy the secret again (§6) and recreate `server portal` |
| `Realm does not exist` | Realm not imported (`KC_REALM_ENV` unset or wrong) | Set `KC_REALM_ENV=dev`, then `dc up -d --force-recreate keycloak` |
| *Invalid username or password* in the portal with `admin` | `admin` belongs to the `master` realm | Use a catalogue account (§6) |
| `fc-server` or `demo-portal` keeps restarting with a Logback error | Log directory not writable | Compose sets `LOGGING_FILE_NAME=/tmp/federated-catalogue.log`; keep that setting |
| Queries return nothing after a restart | Graph lost with the container | Rebuild the graph (§7) |
| `start-local.sh` stops at *cannot sign in to Keycloak* | Keycloak administrator password changed | Set `KEYCLOAK_ADMIN_PASSWORD` in `local.env`, or copy the client secret by hand (§6) |
| `Content is not allowed in prolog` in the API log | An overlay schema file is not RDF | Harmless; the bundled schema is used |

Useful checks:

```bash
dc ps                                                         # all services Up / healthy?
curl -s http://localhost:8087/actuator/health                 # API up?
curl -s http://localhost:8090/realms/federated-catalogue-realm/.well-known/openid-configuration \
  | jq -r .issuer                                             # want http://key-server:8090/realms/...
lsof -nP -iTCP:5433 -sTCP:LISTEN                              # who holds a host port?
docker inspect fc-server --format '{{range .Config.Env}}{{println .}}{{end}}' | grep -i keycloak
```

---

## 10. Security notes

* All passwords in `dev.env` and in this guide are **development values**. Never expose this stack
  to a network you do not control.
* Real secrets belong in `local.env`, which git ignores. Never commit a client secret or a personal
  password; if one is committed, rotate it.
* Keycloak listens on all interfaces of your machine (port 8090). On shared networks, bind the
  published ports to `127.0.0.1` (`"127.0.0.1:8090:8090"`) in a local Compose override.

## License

Apache License 2.0. See [`LICENSE`](../LICENSE) and [`NOTICE.md`](../NOTICE.md).
