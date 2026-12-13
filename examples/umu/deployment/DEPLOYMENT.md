# UMU Federated Catalogue: deployment model

Production deployment of the Federated Catalogue for **Uganda Martyrs University (UMU)**:
architecture, organisation and identity design, installation, operations and security hardening.

*Built by Robert Bakyayita.*

| File | Purpose |
|---|---|
| `values-umu.yaml` | Helm values for `deployment/helm/fc-service` |
| `build-realm.sh` | Generates the UMU Keycloak realm from the repository's prod realm |
| `umu-realm.json` | Generated production realm (no users, no secrets, no keys) |
| `install.sh` | Installs or upgrades the release; creates secrets; syncs the client secret |
| `networkpolicy.yaml` | Default-deny network isolation for the namespace |

> **Proposed names.** The host names (`catalogue.umu.ac.ug`, `api.catalogue.umu.ac.ug`,
> `login.catalogue.umu.ac.ug`), the registry (`registry.umu.ac.ug`) and the storage class
> (`umu-retain`) are proposals. Confirm them with UMU ICT; they are set in `values-umu.yaml`,
> and the portal host also in `build-realm.sh`.

---

## 1. Architecture

```
                         Internet / campus network
                                     │  HTTPS (Let's Encrypt via cert-manager)
                       ┌─────────────┴──────────────┐
                       │  Ingress controller (Traefik)
                       └──┬──────────────┬─────────┬┘
         catalogue.umu.ac.ug   api.catalogue…   login.catalogue…
                          │              │         │
               ┌──────────▼───┐   ┌──────▼─────┐ ┌─▼──────────┐
               │ Portal  ×2   │──▶│ API  ×1    │ │ Keycloak ×1│
               │ (UMU brand)  │   │ catalogue  │─▶│ realm "umu"│
               └──────────────┘   └──┬─────┬───┘ └─────┬──────┘
                                     │     │           │
                              ┌──────▼─┐ ┌─▼───────────▼─┐
                              │ Fuseki │ │  PostgreSQL   │
                              │ graph  │ │ catalogue +   │
                              └────────┘ │ Keycloak data │
                                         └───────────────┘
            namespace umu-catalogue · default-deny NetworkPolicy · all secrets in Secrets
```

| Component | Workload | Replicas | Storage | Exposed |
|---|---|---|---|---|
| Portal | Deployment `fc-demo-portal` | 2 (sticky sessions) | none | `catalogue.umu.ac.ug` |
| Catalogue API | Deployment `fc-service` | 1 | 50 Gi file store (Retain) | `api.catalogue.umu.ac.ug` |
| Keycloak 26 | StatefulSet `fc-keycloak` | 1 | in PostgreSQL | `login.catalogue.umu.ac.ug` |
| Fuseki (graph) | StatefulSet `fc-fuseki` | 1 | 30 Gi | internal only |
| PostgreSQL 18 | StatefulSet `fc-postgres` | 1 | 20 Gi | internal only |

**Sizing.** Requests total 1.2 CPU and 5 GiB memory; limits 5.5 CPU and 9 GiB (PostgreSQL has no
limits set in the chart; give it at least 0.5 CPU and 1 GiB). Three worker nodes of 4 vCPU / 16 GiB
leave room for rolling upgrades and the loss of one node. The catalogue holds
metadata, not the records themselves, so storage grows slowly: the ten UMU sample records produce
348 graph statements.

---

## 2. Organisation and identity model

### UMU is one participant

A Gaia-X participant is a **legal person**. UMU is one legal entity, so it is registered once, as
`did:web:umu.ac.ug`, with the Nkozi and Kampala (Rubaga) campuses and its faculties described *inside*
its participant credential (see `../credentials/01-participant-umu.json`).

Faculties, institutes and directorates are **not** separate participants:

* they do not sign contracts or credentials in their own name;
* separate participants would split UMU's records across identities, and users who serve more than one
  unit could not be expressed (a user belongs to exactly one participant);
* who may publish what is already controlled by roles, which is where it belongs.

Add a participant only for a **separate legal entity**: an affiliated college, a partner university
in a shared federation, or a research consortium with its own registration.

### Roles map to job functions

| Job function | Example account | Roles |
|---|---|---|
| Catalogue operator (UMU ICT platform team) | named staff, 2FA | `Ro-MU-CA` |
| Participant administrator (Director ICT) | `ict.director` | `Ro-MU-A`, `QUERY_EXECUTE`, `SCHEMA_READ` |
| User administrator (identity officer) | `identity.officer` | `Ro-PA-A`, `ASSET_READ` |
| Publisher (Registrar, Library, Research) | `registrar`, `librarian`, `research.director` | `asset-editor` (create, read, update, query, schema read) |
| Auditor (Quality Assurance) | `quality.assurance` | `asset-reader` |
| Reader (staff, students) | `student` | `ASSET_READ` |

The staging personas created by `../seed.sh` hold the individual permissions, so the test suite can
check each one. In production, `asset-editor` and `asset-reader` are composite roles already in the realm; assign them rather than
the individual permissions, so a later permission change is made in one place. The access rules are
pinned by the 41-case suite in `../TEST-PLAN.md`; run it against staging after every realm change.

### Realm `umu`

`build-realm.sh` derives the realm from `keycloak/realms/prod/fc-realm.json`, so UMU inherits the
upstream roles, scopes and the `participant_id` claim mapper, and adds:

| Area | Setting |
|---|---|
| Transport | TLS required for all non-local traffic (`sslRequired: external`); HSTS header |
| Brute force | locked after 5 failures; wait grows by 60 s up to 15 min; no permanent lockout |
| Passwords | 12+ characters, upper, lower, digit, special; not the username or email; last 5 not reused |
| Tokens | access token 5 min; refresh tokens single-use; SSO idle 30 min, maximum 10 h |
| Audit | login and admin events on, kept 90 days |
| Portal client | one redirect host; code flow with PKCE S256; password grant off |
| Contents | no people, no client secret, no signing keys: all created fresh on import |
| Theme | stock `keycloak` (the upstream realm names a theme that does not exist) |

### Single sign-on with UMU accounts (recommended next step)

If UMU staff and students already sign in with a university directory (Microsoft Entra ID or Google
Workspace), add it as an **identity provider** in the `umu` realm, so nobody needs a separate catalogue
password. Use an attribute mapper on the identity provider to set `participantId` to `did:web:umu.ac.ug`
for every brokered user. Give new users `ASSET_READ` by default, and grant publishing roles in the
portal. Accounts created this way are managed by the directory; turn off local password reset for them.

### Organisation identifier

`did:web:umu.ac.ug` resolves to `https://umu.ac.ug/.well-known/did.json`, which is served by the
**main university website**, not by this cluster. Arrange with the web team to publish the DID
document there. The chart's own DID server (`did.enabled`) would create a different identifier
(`did:web:did.catalogue.umu.ac.ug`), so it stays off.

---

## 3. Environments

| | Staging | Production |
|---|---|---|
| Namespace | `umu-catalogue-staging` | `umu-catalogue` |
| Portal host | `catalogue-staging.umu.ac.ug` | `catalogue.umu.ac.ug` |
| Realm build | `ALLOW_PASSWORD_GRANT=1 ./build-realm.sh catalogue-staging.umu.ac.ug umu-realm-staging.json` | `./build-realm.sh` |
| Password grant | on (seed script, test suite) | off |
| Data | sample records from `../seed.sh` | real records only |

Every change goes to staging first, passes `../tests/run.sh`, then goes to production.

---

## 4. Prerequisites

* Kubernetes 1.29+ with a CNI that enforces NetworkPolicy (Calico, Cilium).
* Traefik ingress controller in namespace `traefik` and cert-manager with a `letsencrypt` ClusterIssuer
  (`deployment/cert-manager/clusterissuer.yaml`); see `deployment/helm/fc-service/README.md`, steps 1–4.
* StorageClass `umu-retain` with `reclaimPolicy: Retain`, and volume snapshots if available.
* DNS records for the three hosts pointing at the ingress address.
* A container registry, and an image pull secret `umu-registry` in the namespace.
* `kubectl`, `helm`, `jq` and `openssl` on the operator's workstation.

## 5. Build the images

The published images do not yet contain the fixes made on this branch (role-escalation guard,
blank-node and named-graph indexing, malformed-JSON rejection) or the UMU portal branding, so UMU
builds its own from a tagged commit:

```bash
TAG=2.1.0-umu.1
docker build --target fc-service-server -t registry.umu.ac.ug/catalogue/fc-service-server:$TAG .
docker build --target fc-demo-portal    -t registry.umu.ac.ug/catalogue/fc-demo-portal:$TAG .
docker push registry.umu.ac.ug/catalogue/fc-service-server:$TAG
docker push registry.umu.ac.ug/catalogue/fc-demo-portal:$TAG
```

Scan both images (for example `trivy image …`) before the first push and on every rebuild.
Bump `TAG` and `image.tag` / `portal.image.tag` together; never deploy `latest`.

## 6. Install

```bash
cd examples/umu/deployment
./build-realm.sh            # only if the portal host changed
./install.sh                # asks for confirmation; ASSUME_YES=1 to skip
```

`install.sh` is safe to re-run. It:

1. creates the namespace, and the secrets `fc-postgres`, `umu-keycloak-admin` and
   `fc-keycloak-client-secret` with random values, **only when missing**, never printing them;
2. installs the chart with `values-umu.yaml` and the realm passed by `--set-file`;
3. waits for Keycloak, reads the client secret Keycloak generated, from inside the Keycloak pod, and
   stores it in `fc-keycloak-client-secret` (restarting the API and portal when it changed). The secret
   is never written to the realm file or its ConfigMap;
4. applies `networkpolicy.yaml` and waits for the rollout.

## 7. Go-live

1. **First operator.** In the Keycloak admin console (`https://login.catalogue.umu.ac.ug/auth/admin`,
   bootstrap credentials in Secret `umu-keycloak-admin`), create a named administrator in the `master`
   realm with two-factor sign-in, then **disable `umu-bootstrap-admin`**.
2. **Catalogue operator.** In realm `umu`, create the platform team's accounts with role `Ro-MU-CA`
   and require *Configure OTP* as a required action.
3. **Register UMU.** Sign in to the portal as a catalogue operator and register the participant from
   `../credentials/01-participant-umu.json`.
4. **Initial records.** The publishing credentials are loaded once, in a change window, by running
   `../seed.sh` against production with the password grant enabled on the portal client *for the
   duration of the load only* (Keycloak admin console → Clients → `federated-catalogue` → *Direct
   access grants*), then disabled again. The sample personas are for staging; create real staff
   accounts instead (or use single sign-on, above).
5. **Verify.** `curl -s https://api.catalogue.umu.ac.ug/actuator/health` returns `UP`; signing in to
   the portal as a publisher shows the UMU branding and the participant; a reader cannot publish.

## 8. Operations

### Backup and restore

| Data | Where | Backup | Restore |
|---|---|---|---|
| Catalogue metadata, users' roles, Keycloak realm | PostgreSQL | nightly `pg_dumpall` to off-cluster storage, 30 days kept | `psql < dump` into a fresh StatefulSet |
| Asset files, schemas | PVC `fc-service-filestore` | nightly volume snapshot | restore the snapshot to a new PVC |
| Graph | Fuseki | **not needed**: derived data | `POST /admin/graph/rebuild` as a catalogue operator |
| Secrets | namespace | export once to UMU's password vault | recreate before `install.sh` |

Proposed targets: **RPO 24 h, RTO 4 h**. Rehearse a full restore into the staging namespace every
quarter, and record the time it took.

```bash
# Nightly database dump (run from a CronJob or the backup host)
kubectl -n umu-catalogue exec fc-postgres-0 -- \
  sh -c 'pg_dumpall -U "$POSTGRES_USER"' | gzip > umu-catalogue-$(date +%F).sql.gz
```

### Monitoring

* Liveness: `GET https://api.catalogue.umu.ac.ug/actuator/health` (public, status only) and the
  portal's `/actuator/health`. Alert after two failed checks in five minutes.
* Keycloak: health and metrics are enabled (`KC_HEALTH_ENABLED`, `KC_METRICS_ENABLED`) on the
  management port 9000. `networkpolicy.yaml` blocks it by default: add a rule allowing the
  monitoring namespace to reach Keycloak on 9000 before scraping.
* Security: review Keycloak login events weekly for `USER_DISABLED_BY_TEMPORARY_LOCKOUT` bursts, and
  admin events for role changes.
* Capacity: alert when any PVC passes 80 %.

### Scaling

* **Portal:** scale freely; sessions are kept on one pod by the sticky cookie.
* **API:** the file store is ReadWriteOnce, so one replica. For two or more, move `persistence` to a
  ReadWriteMany class (for example Longhorn RWX or NFS) and set `replicaCount`.
* **Keycloak:** for two replicas, the chart's headless service provides the cluster cache; port 7800
  is already open between Keycloak pods in `networkpolicy.yaml`.

### Upgrades

1. Build and push new images with a new tag; update both tags in `values-umu.yaml`.
2. Deploy to staging, run `../tests/run.sh`, then `./install.sh` in production.
3. Keycloak imports the realm **only on first start**. Later realm changes are made in the admin
   console or with `kcadm.sh`, and recorded by re-running `build-realm.sh` so the file stays the
   record of the intended state.
4. Roll back with `helm rollback umu-catalogue <revision>`.

---

## 9. Security hardening

### Applied in this model

| # | Control | Where |
|---|---|---|
| H-1 | No password in values or ConfigMaps; all from Secrets created at install | `values-umu.yaml`, `install.sh` |
| H-2 | Client secret generated by Keycloak, never stored in git or in the realm ConfigMap | `build-realm.sh`, `install.sh` |
| H-3 | Default-deny network policy; Fuseki and PostgreSQL unreachable from outside the namespace | `networkpolicy.yaml` |
| H-4 | TLS everywhere; HSTS; PKCE; password grant off; single redirect host | realm |
| H-5 | Brute-force lockout, strong password policy, 5-minute access tokens, single-use refresh tokens | realm |
| H-6 | Login and admin audit events, 90 days | realm |
| H-7 | Non-root, read-only root file system, no capabilities, for API and portal (chart default) | chart |
| H-8 | Retain storage class, so data survives an uninstall | `values-umu.yaml` |
| H-9 | Pinned image tags from UMU's registry; vulnerability scan before push | §5 |
| H-10 | Role-escalation guard: user administrators cannot grant roles they do not hold, or `ADMIN_ALL` | server fix on this branch, `TEST-PLAN.md` |
| H-11 | Actuator: only `/actuator/health` is anonymous; `info` and `graph-rebuild` require sign-in (verified) | server |

### Findings in the repository that UMU must act on

| # | Finding | Action |
|---|---|---|
| F-1 | Committed credentials: the local client secret and a user password in `notes.md` and `docker/dev.env`; a client secret and a **plain-text** password for catalogue administrator `kinga` in the prod and staging realm files (already on `origin/main`). | **Done on this branch:** local client secret rotated (old one rejected), now kept in git-ignored `docker/local.env`; `robert` password reset (must be changed at next login); `notes.md` untracked; `kinga` and the client secret removed from both realm files. **Still to do:** rotate the `EDH8…` secret and the `kinga` password on any server that imported those realm files. They stay readable in public git history. |
| F-2 | The chart's default values contain development passwords (`admin`/`admin`, `keycloak`, `neo12345`). | Never install with default values; `values-umu.yaml` overrides every one. |
| F-3 | Eight chart templates rendered `###apiVersion:` (the licence header swallowed the line break), so Kubernetes would have rejected the realm ConfigMap and the API and portal Ingresses. | **Fixed** in this branch; all renders now pass schema validation. |
| F-4 | The prod realm names a login theme (`federated-catalogue-realm`) that does not exist; Keycloak logs an error and falls back. | UMU realm uses `keycloak`; a UMU login theme can be added later. |
| F-5 | Keycloak and the catalogue share one database account, which is also the database superuser. | Next iteration: separate database users with privileges on their own database only. |
| F-6 | `/query` returned 500 instead of 400 for unsupported or update statements (`TEST-PLAN.md`, D-2). | **Fixed on this branch:** statements are checked before they reach the graph store; updates and non-SELECT forms get 400 with the reason. |
| F-7 | With messaging on and no subscriber, change notifications failed with 503 (`TEST-PLAN.md`, D-3). | **Fixed on this branch:** the publisher creates its stream when missing. Messaging stays off for UMU (`PUBLISHER_IMPL=none`) until a system consumes the notifications. |
| F-8 | The bootstrap Keycloak administrator is a shared account. | Disable it at go-live (§7, step 1). |
| F-9 | Two-factor sign-in is not yet enforced for administrators by policy. | Require OTP for `Ro-MU-CA` and `Ro-MU-A` holders (required action now; a conditional OTP flow later). |
| F-10 | PostgreSQL starts as root to initialise its data directory (chart comment explains why). | Accepted; it is reachable only from the API and Keycloak (H-3). |

---

## 10. What was verified

Tests run during preparation, on the local stack and with Helm:

| Check | Result |
|---|---|
| `helm lint` with UMU values and realm | passed |
| `kubeconform -strict` (Kubernetes 1.31) on the stock chart, the UMU render, the DID-enabled render, and `networkpolicy.yaml` | 20/20, 19/19, 25/25, 6/6 valid (stock render had 3 invalid objects before fix F-3) |
| Default chart render unchanged by the new options (`portal.extraEnv`, `keycloak.realmJson`, `postgresql.auth.existingSecret`, portal `imagePullSecrets`) | identical apart from one blank line |
| UMU render contains no plaintext password; PostgreSQL password from Secret | confirmed |
| Realm imports into Keycloak 26 | 201 Created; 20 client roles; fresh 32-character client secret and new signing keys |
| Weak password `Umu-2026!x` | refused: "minimum length 12" |
| Token for a UMU user | carries `participant_id: did:web:umu.ac.ug` and the role claims |
| Password grant on the portal client | refused: `unauthorized_client` |
| Service account can manage users (needed by the API) | 200 |
| Five wrong passwords in the real login form, then the right one | refused; Keycloak recorded `USER_DISABLED_BY_TEMPORARY_LOCKOUT` |
| `install.sh` client-secret step, run inside the Keycloak container | read the generated secret exactly; left no credentials file |

**Not yet done:** an installation on a real cluster. Run `install.sh` into the staging namespace
first, then `../tests/run.sh` against it.
