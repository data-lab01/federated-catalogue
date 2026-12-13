# Uganda Martyrs University (UMU) — catalogue reference model

UMU set up as a full participant of the Federated Catalogue: the university itself, its campuses and
faculties, the services it offers, the resources behind them, and the staff who publish and govern them.

`seed.sh` builds all of it on a running stack in under a minute and is safe to re-run.

> **Sample data.** Personas are fictional. Registration numbers, the programme list and the
> organisational structure are sample values — verify them against official UMU records before any
> production use. Account emails use the reserved `.invalid` domain, so no message can ever reach a
> real UMU mailbox.

## Quick start

```bash
cd docker && ./dev.sh build && docker compose --env-file dev.env up -d   # if the stack is not running
cd ../examples/umu && ./seed.sh
```

Then open the portal at http://localhost:8000, choose **Login**, and sign in with any account below.

## Accounts

All accounts use the password `Umu-Local-2026!` (local stacks only; set `UMU_PASSWORD` to change it).
Users sign in with their email address.

| Account | Person (fictional) | University function | Catalogue roles |
|---|---|---|---|
| `ict.director@umu.ac.ug.invalid` | Grace Nakimuli | Director of ICT Services — participant administrator | `Ro-MU-A`, `ASSET_CREATE/READ/UPDATE/DELETE`, `QUERY_EXECUTE`, `SCHEMA_READ` |
| `identity.officer@umu.ac.ug.invalid` | Brian Ssekandi | ICT Identity and Access Officer — manages UMU accounts | `Ro-PA-A`, `ASSET_READ` |
| `registrar@umu.ac.ug.invalid` | Agnes Namuli | Academic Registrar — owns student and programme records | `ASSET_CREATE/READ/UPDATE`, `QUERY_EXECUTE` |
| `librarian@umu.ac.ug.invalid` | Joseph Okello | University Librarian | `ASSET_CREATE/READ/UPDATE` |
| `research.director@umu.ac.ug.invalid` | Patricia Achieng | Director of Research and Postgraduate Studies | `ASSET_CREATE/READ/UPDATE`, `QUERY_EXECUTE`, `SCHEMA_READ` |
| `quality.assurance@umu.ac.ug.invalid` | Martin Tumwine | Quality Assurance Officer — read-only auditor | `ASSET_READ`, `QUERY_EXECUTE`, `SCHEMA_READ` |
| `student@umu.ac.ug.invalid` | Sarah Nabirye | Student, BSc Agriculture | `ASSET_READ` |

Every account belongs to the participant `did:web:umu.ac.ug` (Keycloak group of the same name), so
participant-scoped rules apply to all of them. Platform-wide administration (`ADMIN_ALL`,
`Ro-MU-CA`) stays with the catalogue operator, not with UMU.

## What gets published

| # | Asset | Gaia-X 2511 type | Published by |
|---|---|---|---|
| 01 | Uganda Martyrs University — campuses (Nkozi, Kampala) and 11 organisational units | `gx:LegalPerson` (participant) | catalogue operator |
| 02 | UMU Student Information System | `gx:ServiceOffering` | Academic Registrar |
| 03 | UMU E-Learning Platform | `gx:ServiceOffering` | Director of ICT Services |
| 04 | UMU Library Catalogue and E-Resources | `gx:ServiceOffering` | University Librarian |
| 05 | UMU Research Data Repository | `gx:ServiceOffering` | Director of Research |
| 06 | UMU Transcript and Award Verification | `gx:ServiceOffering` | Academic Registrar |
| 07 | Nkozi Campus Data Centre | `gx:Datacenter` | Director of ICT Services |
| 08 | Student Information System application | `gx:SoftwareResource` | Director of ICT Services |
| 09 | Academic Programmes Catalogue 2026/2027 (7 programmes) | `gx:DataProduct` | Academic Registrar |
| 10 | Nkozi Agricultural Field Trials 2025 (sample dataset) | `gx:DataProduct` | Director of Research |

Each file in `credentials/` is a W3C VC 2.0 presentation issued by `did:web:umu.ac.ug`. Services
link to the resources they run on (`gx:aggregationOfResources`), so the graph connects
*service → software → data centre* and *repository → dataset*. Gaia-X terms carry the trust-framework
semantics; schema.org terms carry the university detail (programmes, audiences, coverage, licences).

Signatures are not required by the default local profile. For the strict profile, sign each
credential as a VC-JWT with the tools in `../../fc-tools/signing/`.

## Querying the UMU graph

The graph stores each claim as an RDF 1.2 triple term annotated with its credential subject, so
patterns use `<<( s p o )>>`:

```sparql
PREFIX s: <http://schema.org/>
SELECT ?programme ?years ?faculty WHERE {
  <<( ?p a s:EducationalOccupationalProgram )>> ?a ?b .
  <<( ?p s:name ?programme )>>       ?c ?d .
  <<( ?p s:timeToComplete ?years )>> ?e ?f .
  <<( ?p s:provider ?fac )>>         ?g ?h .
  <<( ?fac s:name ?faculty )>>       ?i ?j .
} ORDER BY ?programme
```

Send it as the quality-assurance or registrar account:

```bash
TOKEN=$(curl -s http://key-server:8090/realms/federated-catalogue-realm/protocol/openid-connect/token \
  -d grant_type=password -d client_id=federated-catalogue -d client_secret="$(grep FC_CLIENT_SECRET ../../docker/local.env | cut -d= -f2)" \
  -d username=quality.assurance@umu.ac.ug.invalid --data-urlencode 'password=Umu-Local-2026!' | jq -r .access_token)
curl -s -H "Authorization: Bearer $TOKEN" -H 'Content-Type: application/sparql-query' \
  -H 'Accept: application/sparql-results+json' --data-binary @query.rq http://localhost:8087/query
```

## Testing

[`TEST-PLAN.md`](TEST-PLAN.md) is the role-based test plan and latest report: 41 cases covering sign-in,
discovery, publishing, deletion, queries, account management and platform administration for every
UMU persona. Run it with:

```bash
./tests/run.sh     # writes tests/reports/index.html and tests/reports/junit.xml
```

## Portal branding

The portal at http://localhost:8000 runs as the **UMU Federated Catalogue**. `docker/dev.env` sets
`PORTAL_PROFILE=umu`, which activates `fc-demo-portal/src/main/resources/application-umu.yml`.
The pages read their branding from `GET /branding`, which is public because the sign-in page
needs it before anyone has logged in. Only presentation settings are exposed.

| Property (`portal.branding.*`) | UMU value | Notes |
|---|---|---|
| `name` | UMU Federated Catalogue | Header, tab title, welcome card |
| `organisation` | Uganda Martyrs University | Shown beside the name |
| `tagline` | Sign in with your UMU account… | Sign-in card |
| `primary-colour` | `#12355B` | **Placeholder**, not from an official UMU brand guide |
| `accent-colour` | `#C8A13A` | **Placeholder** |
| `logo-url` | *(empty)* | An icon is shown when no logo is set |
| `support-url` | https://umu.ac.ug | Footer "Help" link |
| `footer-text` | Uganda Martyrs University · Nkozi, Uganda | |
| `credit` | Built by Robert Bakyayita | Small line under the footer; hidden when empty |

To apply UMU's official identity:

1. Replace the two colours with the official hex values.
2. Put a logo that UMU has approved for this use in `fc-demo-portal/src/main/resources/static/images/`.
3. Set `logo-url: /images/<file>`.

Every property can also be set through an environment variable, e.g.
`PORTAL_BRANDING_PRIMARY_COLOUR=#123456`. The portal refuses to start with a value that isn't
6-digit hex, or a URL that isn't http(s) or site-relative. Set `PORTAL_PROFILE=` (empty) to get
the neutral Federated Catalogue look.

## Configuration

| Variable | Default | Purpose |
|---|---|---|
| `FC_URL` | `http://localhost:8087` | Catalogue API |
| `KC_URL` | `http://key-server:8090` | Keycloak |
| `REALM` | `federated-catalogue-realm` | Keycloak realm |
| `CLIENT_SECRET` | value from `docker/dev.env` | OIDC client secret |
| `CATALOGUE_ADMIN_USER` / `_PASSWORD` | `fc-ca-test` / realm default | Operator account that registers the participant |
| `KC_ADMIN_USER` / `_PASSWORD` | `admin` / `admin` | Keycloak admin (sets passwords and profiles) |
| `UMU_PASSWORD` | `Umu-Local-2026!` | Password for all UMU accounts |
| `EMAIL_DOMAIN` | `umu.ac.ug.invalid` | Account email domain |

Requires `curl` and `jq`; runs on the bash that ships with macOS (3.2) and on Linux.

## Using this model for another organisation

`examples/new-organisation.sh` creates the same model for another university or company. See
[`docs/adapting-to-another-organisation.md`](../../docs/adapting-to-another-organisation.md), and
[`docs/administration.md`](../../docs/administration.md) for the administration flow.
