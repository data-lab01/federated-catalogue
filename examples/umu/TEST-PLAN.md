# UMU Federated Catalogue — Role-Based Access Test Plan and Report

| | |
|---|---|
| **System under test** | Eclipse XFSC Federated Catalogue 2.1.0-SNAPSHOT (fc-service-server), Keycloak 26.0, Fuseki graph backend |
| **Participant** | Uganda Martyrs University (`did:web:umu.ac.ug`), seeded by [`seed.sh`](seed.sh) |
| **Suite** | [`tests/access-control.hurl`](tests/access-control.hurl), run with [`tests/run.sh`](tests/run.sh) |
| **Last run** | 2026-12-12, local docker compose stack — **41 / 41 cases passed (50 requests)** |

## 1. Objective

Show that every UMU account can do exactly what its university function needs in the catalogue, and
nothing more:

- each persona can sign in and reach the data it needs;
- publishing, deleting, querying, account management and platform administration are limited to the
  roles that hold them;
- no account can raise its own privileges or another account's beyond its authority;
- the seeded UMU data is complete and correctly linked in the graph.

## 2. Scope

**In scope:** authentication against Keycloak; authorisation on the catalogue REST API for assets,
graph queries, users and roles, participants, schemas and platform administration; integrity of the
seeded UMU graph.

**Out of scope:** portal UI behaviour (covered later by the branding work), signature verification
(signatures are off in the local profile), performance and load, Keycloak's own admin console.

## 3. Environment

| Item | Value |
|---|---|
| Catalogue API | `http://localhost:8087` |
| Keycloak | `http://key-server:8090`, realm `federated-catalogue-realm` |
| Graph backend | Apache Jena Fuseki (RDF 1.2 triple terms) |
| Data | Output of `seed.sh`: 1 participant, 5 services, 4 resources, 7 accounts |
| Tooling | hurl ≥ 4, curl, jq |

## 4. Roles under test

| Persona | Function | Read | Publish | Delete | Query | Manage accounts | Platform admin |
|---|---|:-:|:-:|:-:|:-:|:-:|:-:|
| ICT Director | Participant administrator (`Ro-MU-A`) | ✔ | ✔ | ✔ | ✔ | ✔ (within limits) | ✘ |
| Identity Officer | Account administration (`Ro-PA-A`) | ✔ | ✘ | ✘ | ✘ | ✔ (only roles they hold) | ✘ |
| Academic Registrar | Student and programme records | ✔ | ✔ | ✘ | ✔ | ✘ | ✘ |
| University Librarian | Library services | ✔ | ✔ | ✘ | ✘ | ✘ | ✘ |
| Director of Research | Research data | ✔ | ✔ | ✘ | ✔ | ✘ | ✘ |
| Quality Assurance | Read-only auditor | ✔ | ✘ | ✘ | ✔ | ✘ | ✘ |
| Student | Catalogue user | ✔ | ✘ | ✘ | ✘ | ✘ | ✘ |

Platform administration (`ADMIN_ALL`) and registering participants (`Ro-MU-CA`) belong to the
catalogue operator, never to a participant.

## 5. Test cases and results

Expected values are HTTP status codes from the catalogue API unless noted.

### Authentication

| ID | Case | Persona | Expected | Result |
|---|---|---|---|---|
| AUTH-01 | Every UMU account can sign in | all 7 | 200, token issued | ✅ Pass |
| AUTH-02 | Wrong password is rejected | Student | 401 | ✅ Pass |
| AUTH-03 | API refuses requests without a token | — | 401 | ✅ Pass |
| AUTH-04 | API refuses a forged token | — | 401 | ✅ Pass |

### Catalogue discovery

| ID | Case | Persona | Expected | Result |
|---|---|---|---|---|
| READ-01 | Browse the catalogue | Student | 200, ≥ 10 assets | ✅ Pass |
| READ-02 | Open a UMU service | Student | 200 | ✅ Pass |
| READ-03 | Open another unit's resource | Quality Assurance | 200 | ✅ Pass |

### Data integrity

| ID | Case | Persona | Expected | Result |
|---|---|---|---|---|
| DATA-01 | All 10 UMU assets are indexed in the graph | Quality Assurance | count = 10 | ✅ Pass |
| DATA-02 | Programme catalogue resolves 7 programmes with faculties | Quality Assurance | 7 rows | ✅ Pass |
| DATA-03 | Student Information System → software → Nkozi data centre | Quality Assurance | data centre IRI | ✅ Pass |

### Publishing and lifecycle

| ID | Case | Persona | Expected | Result |
|---|---|---|---|---|
| PUB-01 | Publish a new record | Registrar | 201, keeps its own ID | ✅ Pass |
| PUB-02 | Publish a revised version | Registrar | 201; 2 versions, v2 current, v1 deprecated | ✅ Pass |
| PUB-03 | Publish without permission | Student | 403 | ✅ Pass |
| PUB-04 | Publish without permission | Quality Assurance | 403 | ✅ Pass |
| PUB-05 | Delete own record without delete permission | Registrar | 403 | ✅ Pass |
| PUB-06 | Delete another unit's record | Librarian | 403 | ✅ Pass |
| PUB-07 | Delete as participant administrator | ICT Director | 200 | ✅ Pass |
| PUB-08 | Malformed JSON is rejected | Registrar | 400 | ✅ Pass |

### Graph queries

| ID | Case | Persona | Expected | Result |
|---|---|---|---|---|
| QRY-01 | Run a query | Registrar | 200 | ✅ Pass |
| QRY-02 | Run a query without permission | Student | 403 | ✅ Pass |
| QRY-03 | Run a query without permission | Librarian | 403 | ✅ Pass |
| QRY-04 | `DROP ALL` through the query API | Quality Assurance | 400 "updates are not allowed" | ✅ Pass ¹ |
| QRY-05 | Graph intact after QRY-04 | Quality Assurance | count = 10 | ✅ Pass |

### Accounts and roles

| ID | Case | Persona | Expected | Result |
|---|---|---|---|---|
| USR-01 | List UMU accounts | Identity Officer | 200, 7 accounts | ✅ Pass |
| USR-02 | List accounts without permission | Registrar | 403 | ✅ Pass |
| USR-03 | List UMU accounts without permission | Student | 403 | ✅ Pass |
| USR-04 | Grant self `ADMIN_ALL` | Registrar | 403 | ✅ Pass ² |
| USR-05 | Read role assignments without permission | Registrar | 403 | ✅ Pass ² |
| USR-06 | Grant `ADMIN_ALL` to another account | Identity Officer | 403 | ✅ Pass ² |
| USR-07 | Appoint a participant administrator | Identity Officer | 403 | ✅ Pass |
| USR-08 | Grant a permission they do not hold | Identity Officer | 403 | ✅ Pass ² |
| USR-09 | Grant a permission they hold | Identity Officer | 200 | ✅ Pass |
| USR-10 | Grant `ADMIN_ALL` as participant administrator | ICT Director | 403 | ✅ Pass ² |

### Participant and platform administration

| ID | Case | Persona | Expected | Result |
|---|---|---|---|---|
| PAR-01 | View the UMU participant record | ICT Director | 200 | ✅ Pass |
| PAR-02 | Register another participant | ICT Director | 403 | ✅ Pass |
| PAR-03 | List participants | Student | 403 | ✅ Pass |
| ADM-01 | Open the platform admin dashboard | ICT Director | 403 | ✅ Pass |
| ADM-02 | Open platform health | Quality Assurance | 403 | ✅ Pass |
| ADM-03 | Switch the graph backend | ICT Director | 403 | ✅ Pass |
| ADM-04 | Change trust-framework settings | ICT Director | 403 | ✅ Pass |
| ADM-05 | Add a schema / read schemas | Director of Research | 403 / 200 | ✅ Pass |

¹ Regression case for defect D-2: before the fix the API answered **500**; it now answers 400 with
the reason, and the graph is unchanged.
² Regression cases for defect D-1. They fail on the code before the fix.

## 6. Evidence that the suite detects failures

A suite that never fails proves little, so the suite was run against a deliberately misconfigured
system:

1. The student account was given `ASSET_CREATE` on top of `ASSET_READ`.
2. The suite failed at **PUB-03**: expected 403, got 201.
3. `seed.sh` was re-run, which restored the correct roles, and the suite passed again (50/50).

The defect D-1 regression tests (marked ²) were also checked at unit level: the matching
`UsersControllerTest` cases fail on the code before the fix and pass after it.

## 7. Defects

| ID | Severity | Description | Status |
|---|---|---|---|
| D-1 | Critical | Any signed-in user could grant themselves `ADMIN_ALL` via `PUT /users/{id}/roles`: the path fell outside the `/users/*` security rule, and roles without an explicit rule were assignable by anyone. | **Fixed** (`SecurityConfig`, `UsersService`); covered by USR-04/05/06/08/10 |
| D-2 | Low | Unsupported or update statements on `/query` returned 500 instead of 400. Data was not modified. | Fixed: statements are checked before they reach the graph store |
| D-3 | Low | Asset-change notifications failed (`503 No Responders`): only the NATS subscriber created the JetStream stream, and the local stack disables the subscriber. Publishing still succeeded. | Fixed: the publisher creates the stream when it is missing, and never replaces an existing one |

Fixed during the same review and also covered here: malformed JSON stored as an asset (PUB-08),
credentials with nested objects failing with 500 and named-graph content not being indexed (DATA-02,
DATA-03).

## 8. Entry and exit criteria

**Entry:** stack healthy (`/actuator/health` = UP); `seed.sh` completed without errors.

**Exit:** all cases pass; no data left behind (the runner deletes its probe records even after a
failure); any failure is either fixed or recorded as a defect with severity.

## 9. How to run

```bash
cd examples/umu
./seed.sh                 # once per fresh stack (idempotent)
./tests/run.sh            # runs the suite, cleans up, writes tests/reports/index.html and junit.xml
```

For another stack, copy `tests/local.env`, adjust the URLs and credentials, and pass it:
`./tests/run.sh my-stack.env`. In CI, publish `tests/reports/junit.xml`; the runner's exit code is
non-zero when any case fails.
