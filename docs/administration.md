# Federated Catalogue: administration guide

How the Federated Catalogue is administered, from the system administrator down to the people
who publish and read records. The examples use the Uganda Martyrs University (UMU) reference model
running locally (see [`docker/README.md`](../docker/README.md)). To run the same model for another
organisation, see [adapting to another organisation](adapting-to-another-organisation.md).

Built by Robert Bakyayita.

---

## 1. Who administers what

The Federated Catalogue has four administrative levels. Each level can only hand out what it holds
itself: a user administrator cannot create a catalogue administrator.

| Level | Who (UMU model) | Role | Signs in at | Responsible for |
|---|---|---|---|---|
| **1. System administrator** | ICT operations, outside the catalogue | Keycloak `master` realm administrator | Keycloak console, http://localhost:8090/admin | Keycloak itself, realms, clients, client secrets, password policy, sign-in security; servers, backups, upgrades |
| **2. Catalogue administrator** | Catalogue operator (`fc-ca-test`, `robert`) | `Ro-MU-CA`, plus `ADMIN_ALL` for the admin pages | Portal, http://localhost:8000 | Registering participants (organisations), schemas, trust frameworks, graph maintenance, all records |
| **3. Participant administrator** | UMU Director of ICT (`ict.director`) | `Ro-MU-A` | Portal | UMU's participant record, UMU's users and their roles |
| **4. User administrator** | UMU Identity and Access Officer (`identity.officer`) | `Ro-PA-A` | Portal | Creating and updating UMU accounts, within the roles they hold |

Below them are the people who use the catalogue: publishers (`ASSET_CREATE`, `ASSET_UPDATE`),
analysts (`QUERY_EXECUTE`), and readers (`ASSET_READ`).

### Roles

Roles are client roles of the `federated-catalogue` client in realm `federated-catalogue-realm`.

| Role | Grants |
|---|---|
| `ADMIN_ALL` | Every action, and the portal Administration pages (Dashboard, User Management, Trust Frameworks, Schema Modules, Graph Database) |
| `Ro-MU-CA` | Catalogue administrator: register, list, update and delete any participant; manage all users |
| `Ro-MU-A` | Participant administrator: update its own participant; manage its own participant's users |
| `Ro-PA-A` | User administrator for its own participant |
| `Ro-AS-A` | Asset administrator |
| `ASSET_CREATE` / `ASSET_READ` / `ASSET_UPDATE` / `ASSET_DELETE` | Records (credentials and other assets) |
| `QUERY_EXECUTE` | SPARQL / Cypher queries on the catalogue graph (`/query`) |
| `SCHEMA_READ` / `SCHEMA_CREATE` / `SCHEMA_UPDATE` / `SCHEMA_DELETE` | Schemas |
| `asset-reader`, `asset-creator`, `asset-editor`, `asset-manager`, `schema-manager` | Convenience bundles of the roles above |

Every user except Keycloak's own administrator carries a `participantId` (the organisation's DID,
e.g. `did:web:umu.ac.ug`). Participant and user administrators act only inside their own participant.

---

## 2. Sign-in accounts (local system)

| Level | Sign in as | Password |
|---|---|---|
| System administrator | `admin` at http://localhost:8090/admin | `KEYCLOAK_ADMIN_PASSWORD` in `docker/dev.env` (`admin` locally) |
| Catalogue administrator | `fc-ca-test` | `CHANGE_ME_dev_only1` (development realm) |
| Catalogue administrator, full admin pages | `robert` | Personal; not recorded in the repository |
| Participant administrator | `ict.director@umu.ac.ug.invalid` | UMU sample password, see [`examples/umu/README.md`](../examples/umu/README.md) |
| User administrator | `identity.officer@umu.ac.ug.invalid` | same |
| Publishers | `registrar@…`, `librarian@…`, `research.director@…` | same |
| Analyst | `quality.assurance@…` | same |
| Reader | `student@…` | same |

These passwords are development values for a machine nobody else can reach. A production
installation generates its own: see [`examples/umu/deployment/DEPLOYMENT.md`](../examples/umu/deployment/DEPLOYMENT.md).

---

## 3. Setup flow: from an empty system to a working catalogue

Run each step once. The UMU model scripts all of it (`examples/umu/start-local.sh`); this is what
the script does and how to do it by hand.

### Step 1: System administrator starts the platform

```bash
examples/umu/start-local.sh        # build, start every container, wait for health
```

On the first run Keycloak imports realm `federated-catalogue-realm` and generates the client
secret, which the script saves in the git-ignored `docker/local.env`.

### Step 2: System administrator secures Keycloak

At http://localhost:8090/admin (realm `federated-catalogue-realm`):

1. **Client secret.** Clients → `federated-catalogue` → Credentials. Regenerate it for any shared
   or production system, then update `FC_CLIENT_SECRET` in `docker/local.env` and restart:
   `docker compose --env-file dev.env --env-file local.env up -d server portal` (in `docker/`).
2. **Redirect URIs.** Clients → `federated-catalogue` → Settings → *Valid redirect URIs* and
   *Web origins*: add every address people use to open the portal (for example
   `http://<lan-ip>:8000/*`), or sign-in fails with *Invalid parameter: redirect_uri*.
3. **Password policy, brute-force protection, token lifetime.** Authentication → Policies;
   Realm settings → Security defenses; Realm settings → Tokens. The local realm is permissive
   (8-character passwords, no lockout, 30-day access tokens). The production realm
   (`build-realm.sh`) sets 12 characters with history, lockout, and 5-minute tokens.
4. **Catalogue administrators.** Users → *Add user*. Set the attribute `participantId` if the
   person belongs to an organisation, then Role mapping → *Assign role* → filter by clients →
   `Ro-MU-CA` (and `ADMIN_ALL` for the admin pages). Credentials → *Set password* with
   *Temporary* on, so they choose their own at first sign-in.

### Step 3: Catalogue administrator registers the organisation

A participant is an organisation, described by a signed or plain W3C Verifiable Credential
(`gx:LegalPerson`). Sign in to the portal as a catalogue administrator:

1. **Participants → Add.** Paste the credential, e.g.
   [`examples/umu/credentials/01-participant-umu.json`](../examples/umu/credentials/01-participant-umu.json).
2. **Submit.** The participant appears in the list with its DID (`did:web:umu.ac.ug`).

The same through the API:

```bash
curl -X POST http://localhost:8087/participants -H "Authorization: Bearer $TOKEN" \
     -H 'Content-Type: application/json' --data-binary @examples/umu/credentials/01-participant-umu.json
```

### Step 4: Create the organisation's administrators

Portal → **Users → Add**, as a catalogue administrator:

| Field | Value |
|---|---|
| `participantId` | the organisation's DID, `did:web:umu.ac.ug` |
| `firstName`, `lastName`, `email` | the person; the email becomes the user name |
| `roleIds` | `["Ro-MU-A", ...]` for the participant administrator, `["Ro-PA-A", "ASSET_READ"]` for the user administrator |

The catalogue creates the Keycloak account. Give the person a temporary password in Keycloak
(Users → the user → Credentials → *Set password*, *Temporary* on), or send them a reset email if
the realm has SMTP configured.

### Step 5: The organisation's administrators create their own users

The participant or user administrator signs in to the portal and uses **Users → Add** for their
colleagues. They can only:

- create users in their own participant;
- grant roles they hold themselves.

### Step 6: Publishers add records

Publishers add services, resources and data products as credentials through the API
(`POST /assets`, see http://localhost:8087/api/docs); `examples/umu/seed.sh` shows the calls.
Each record is indexed in the catalogue graph and can be queried by analysts (`POST /query`).

### Step 7: Check the result

```bash
examples/umu/tests/run.sh          # 41 access-control cases, 50 requests
```

---

## 4. Everyday administration

| Task | Who | Where |
|---|---|---|
| Add, change or remove a user; change roles | Participant/user administrator | Portal → Users |
| Reset a password, unlock an account, end sessions | System administrator | Keycloak → Users → the user → Credentials / Sessions |
| Update the organisation's description | Participant administrator | Portal → Participants → Edit |
| Register a new organisation | Catalogue administrator | Portal → Participants → Add |
| Add or update a schema | `SCHEMA_*` or `ADMIN_ALL` | Portal → Administration → Schema Modules, or `POST /schemas` |
| Enable a trust framework | `ADMIN_ALL` | Portal → Administration → Trust Frameworks |
| Rebuild the graph after a restore | `ADMIN_ALL` | Portal → Administration → Graph Database, or `POST /admin/graph/rebuild` |
| See system health and counts | `ADMIN_ALL` | Portal → Administration → Dashboard |
| Change portal name, colours, logo, footer, credit | System administrator | Spring profile `application-<org>.yml`, see §5 |
| Rotate the client secret | System administrator | Keycloak, then `docker/local.env` (§3, step 2) |

**Offboarding:** remove the person's roles or delete them in the portal, then in Keycloak end their
sessions (Users → the user → Sessions → *Sign out*). Tokens already issued stay valid until
they expire: 5 minutes in the production realm (`build-realm.sh`), but 30 days in the local
development realm.

---

## 5. Configuration reference

### Portal branding

Branding is a Spring profile packaged in the portal: `fc-demo-portal/src/main/resources/application-<org>.yml`.

```yaml
portal:
  branding:
    name: UMU Federated Catalogue        # header, tab title
    organisation: Uganda Martyrs University
    tagline: Sign in with your UMU account to discover and publish university services, data and records.
    primary-colour: "#12355B"
    accent-colour: "#C8A13A"
    logo-url: ""                          # e.g. /images/umu-logo.svg
    support-url: https://umu.ac.ug
    footer-text: Uganda Martyrs University · Nkozi, Uganda
    credit: Built by Robert Bakyayita     # empty to hide
```

Select it with `PORTAL_PROFILE=<org>` in `docker/local.env` (Compose) or `portal.extraEnv` in Helm.
The portal validates colours and links at startup and refuses to start on an invalid value.
Check the active branding at http://localhost:8000/branding.

### Platform settings

Docker Compose settings, with defaults and how to override them, are in
[`docker/README.md` §4](../docker/README.md#4-configuration). Kubernetes settings are in the Helm
values: [`examples/umu/deployment/values-umu.yaml`](../examples/umu/deployment/values-umu.yaml).
