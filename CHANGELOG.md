# Changelog

Changes in this fork relative to
[eclipse-xfsc/federated-catalogue](https://github.com/eclipse-xfsc/federated-catalogue) `main`.
The format follows [Keep a Changelog](https://keepachangelog.com/en/1.1.0/).

## [Unreleased]

### Security

- **Privilege escalation fixed.** Any authenticated user could reach the role-update endpoint
  (`/users/{id}/roles`), and the role-assignment check fell through for roles it did not list, so a
  read-only user could grant itself `ADMIN_ALL`. Now `ADMIN_ALL` can only be granted by a catalogue
  administrator, and user administrators can only grant roles they already hold. (`31f7a29`)
- **Committed credentials removed.** The local client secret is kept in the git-ignored
  `docker/local.env`; `dev.env` holds a placeholder. The client secret and the plain-text password of
  user `kinga` were removed from the prod and staging realm files. Anyone who imported those files
  must rotate both. (`02ebf53`)

### Fixed

- Credentials containing **blank nodes** failed with 500; blank nodes now get stable, collision-free
  labels. (`a9bf973`)
- Claims inside **named graphs** (VC 2.0 `verifiableCredential`, `@container: @graph`) were silently
  dropped from the graph; they are now indexed. (`a9bf973`)
- A startup race in the default schema loader caused *schema already exists* conflicts. (`a9bf973`)
- **Malformed JSON** declared as `application/json` was stored as an asset; it is now rejected with
  400. (`ae2e3e9`)
- `/query` answered **500** for syntax errors, SPARQL updates and non-SELECT forms; it now answers 400
  with the reason. Valid queries, including RDF 1.2 triple-term patterns, are unchanged. (`310c5a5`)
- With NATS publishing on and no subscriber, every change notification failed with
  *503 No Responders*; the publisher now creates its JetStream stream when missing. (`a44d268`)
- **Helm chart:** eight templates rendered `###apiVersion:` (the licence header absorbed the line
  break), so Kubernetes rejected the realm ConfigMap and the API and portal Ingresses. (`434529b`)

### Added

- **Portal branding** configured at deploy time (`portal.branding.*`, public `GET /branding`): name,
  organisation, tagline, colours, logo, help link, footer and credit, validated at startup. Profile
  `umu` brands the portal for Uganda Martyrs University. (`c499369`)
- **Helm options:** `portal.extraEnv`, portal `imagePullSecrets`, `keycloak.realmJson`
  (`--set-file`) and `postgresql.auth.existingSecret`; default renders are unchanged. (`434529b`)
- **UMU reference model** (`examples/umu/`): participant, five services and four resources as VC 2.0
  credentials; idempotent seed script; 41-case role-based access-control suite with test plan;
  production deployment model with Helm values, hardened realm generator, install script and
  network policies. (`19b8280`)
- **One-command local startup** `examples/umu/start-local.sh`, and `POSTGRES_HOST_PORT` for machines
  where port 5433 is taken. (`59a89ab`)
- Documentation for Docker Compose, GitHub templates and this changelog.
- **Organisation generator** `examples/new-organisation.sh`: creates the reference model, branding
  profile and deployment model for another university or company from the UMU model.
- **Administration guide** (`docs/administration.md`): administrative levels, roles, sign-in
  accounts and the setup flow from system administrator to users; and
  `docs/adapting-to-another-organisation.md`.

- **Docker Hub images** `wamarobert/federated-catalogue-server`, `-portal` and `-fuseki` for
  `linux/amd64` and `linux/arm64`.

### Changed

- The UMU portal is named **UMU Federated Catalogue**.
- The programme query in the access-control suite is scoped to the organisation's own catalogue, so
  several organisations can share one catalogue.
