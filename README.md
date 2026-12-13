# Federated Catalogue

[![License: Apache 2.0](https://img.shields.io/badge/License-Apache_2.0-blue.svg)](LICENSE)
![Java 21](https://img.shields.io/badge/Java-21-orange.svg)
![Spring Boot 3](https://img.shields.io/badge/Spring_Boot-3-6DB33F.svg)
![Keycloak 26](https://img.shields.io/badge/Keycloak-26-4D4D4D.svg)

The Federated Catalogue is an [Eclipse XFSC](https://projects.eclipse.org/projects/technology.xfsc)
service that publishes and searches **verifiable descriptions** of participants, their service
offerings and resources. Records are W3C Verifiable Credentials (VC 1.1 / VC 2.0, Gaia-X Loire,
JWT-VC); the catalogue checks them, stores them, and indexes every claim in a graph that can be
queried with SPARQL.

This repository is a fork of
[eclipse-xfsc/federated-catalogue](https://github.com/eclipse-xfsc/federated-catalogue). It adds
security and indexing fixes, deploy-time portal branding, and a complete reference model for
**Uganda Martyrs University (UMU)**: sample data, a role-based test suite and a production
deployment model. The UMU reference implementation was built by **Robert Bakyayita**.

---

## Contents

- [Quick start](#quick-start)
- [What this fork adds](#what-this-fork-adds)
- [Architecture](#architecture)
- [Repository layout](#repository-layout)
- [Documentation](#documentation)
- [Building and testing](#building-and-testing)
- [Deployment](#deployment)
- [Contributing, security and support](#contributing-security-and-support)
- [License and acknowledgements](#license-and-acknowledgements)

---

## Quick start

Requirements: Docker (8 GB memory), JDK 21, Maven 3.9+, Git LFS, `curl`, `jq`.

```bash
git clone <repository-url> federated-catalogue && cd federated-catalogue
echo "127.0.0.1 key-server" | sudo tee -a /etc/hosts     # browser must resolve Keycloak
examples/umu/start-local.sh                                # build, start, load UMU data
```

On the first run the script also reads the client secret Keycloak generates and keeps it in
`docker/local.env`, which git ignores. Details: [Docker guide](docker/README.md).

| What | Address | Sign in |
|---|---|---|
| Portal | http://localhost:8000 | `registrar@umu.ac.ug.invalid` / `Umu-Local-2026!` |
| Portal, with administration | http://localhost:8000 | `fc-ca-test` / `CHANGE_ME_dev_only1` |
| Catalogue API and docs | http://localhost:8087/api/docs | Bearer token |
| Keycloak admin console | http://localhost:8090/admin | `admin` / `admin` |

These are **local development credentials**. Every UMU account is listed in
[`examples/umu/README.md`](examples/umu/README.md#accounts).

---

## What this fork adds

| Area | Change |
|---|---|
| Security | User administrators can no longer grant roles they do not hold, or `ADMIN_ALL` (privilege escalation fix) |
| Indexing | Blank nodes and claims inside named graphs (VC 2.0 `verifiableCredential`) are indexed instead of failing or being dropped |
| API | Malformed JSON uploads and unsupported query statements answer **400** instead of being stored or failing with 500 |
| Messaging | The NATS publisher creates its JetStream stream, so change notifications no longer fail with 503 |
| Portal | Deploy-time branding (`portal.branding.*`): name, organisation, colours, logo, footer and credit |
| Helm chart | Fixed templates that rendered invalid manifests; added options for organisation-specific deployments |
| Secrets | Credentials removed from tracked files; machine secrets live in the git-ignored `docker/local.env` |
| UMU reference model | Participant, services and resources as VC 2.0 credentials; seed script; 41-case access-control suite; production deployment model |

Details per change: [`CHANGELOG.md`](CHANGELOG.md).

---

## Architecture

```
 Browser ──► Portal ──► Catalogue API ──► Graph store (Fuseki SPARQL, or Neo4j)
    │                         ├─────────► PostgreSQL (metadata, Keycloak data)
    │                         └─────────► NATS JetStream (change notifications)
    └──────► Keycloak (OIDC sign-in, roles, participants as groups)
```

| Module | Purpose |
|---|---|
| `fc-service-server` | REST API (Spring Boot): assets, participants, users, schemas, queries, administration |
| `fc-service-core` | Verification, credential parsing, claim extraction, asset and schema stores |
| `fc-graphdb-fuseki`, `fc-graphdb-neo4j` | Graph store adapters (SPARQL with RDF 1.2 triple terms; openCypher) |
| `fc-demo-portal` | Web portal (Spring Boot, static pages) with deploy-time branding |
| `fc-service-api`, `fc-service-client` | Generated API model and Java client from [`openapi/fc_openapi.yaml`](openapi/fc_openapi.yaml) |
| `fc-tools`, `fc-test-support` | Tooling and shared test fixtures |

The system context and building-block view are in the upstream
[Architecture Document](https://github.com/eclipse-xfsc/docs/tree/main/federated-catalogue).

---

## Repository layout

```
├── docker/                 Local stack (Docker Compose): docker-compose.yml, dev.env, dev.sh
├── deployment/helm/        Helm chart for Kubernetes
├── keycloak/realms/        Realm definitions (dev, staging, prod)
├── examples/               API walkthroughs; examples/umu/ is the UMU reference model
├── openapi/                OpenAPI specification
├── docs/                   Operator guide, API and CI/CD notes
└── fc-*/                   Maven modules (see Architecture)
```

---

## Documentation

| Topic | Location |
|---|---|
| Running locally with Docker Compose | [`docker/README.md`](docker/README.md) |
| UMU reference model: data, accounts, queries | [`examples/umu/README.md`](examples/umu/README.md) |
| Role-based test plan and results | [`examples/umu/TEST-PLAN.md`](examples/umu/TEST-PLAN.md) |
| Production deployment model (UMU) | [`examples/umu/deployment/DEPLOYMENT.md`](examples/umu/deployment/DEPLOYMENT.md) |
| Helm chart | [`deployment/helm/fc-service/README.md`](deployment/helm/fc-service/README.md) |
| Operator guide: trust frameworks, credential formats, realm | [`docs/operator-guide.md`](docs/operator-guide.md) |
| **Administration: roles, sign-in accounts, setup flow from system administrator to users** | [`docs/administration.md`](docs/administration.md) |
| **Adapting the UMU model to another university or company** | [`docs/adapting-to-another-organisation.md`](docs/adapting-to-another-organisation.md) |
| API reference | [`docs/api-docs.md`](docs/api-docs.md), [`openapi/fc_openapi.yaml`](openapi/fc_openapi.yaml) |
| API walkthroughs | [`examples/README.md`](examples/README.md) |
| CI/CD workflows | [`docs/ci-cd.md`](docs/ci-cd.md) |
| Changes in this fork | [`CHANGELOG.md`](CHANGELOG.md) |

---

## Building and testing

```bash
# Build everything (skip tests)
mvn clean package -DskipTests

# Unit and integration tests
mvn test

# One module, one test class
mvn test -pl fc-service-server -am -Dtest=UsersControllerTest -Dsurefire.failIfNoSpecifiedTests=false

# Role-based API suite against the running local stack (needs Hurl)
examples/umu/tests/run.sh          # report: examples/umu/tests/reports/index.html
```

Some tests start a mock server on port 9090. If another program holds that port, three tests
(`CesAssetPublisherTest`, `CesCompositePublisherTest`, `QueryControllerTest`) fail with
*Address already in use*; free the port and run them again.

Commit messages follow [Conventional Commits](https://www.conventionalcommits.org/)
(`fix(scope): …`, `feat(scope): …`, `docs(scope): …`).

---

## Deployment

| Target | Use | Guide |
|---|---|---|
| Docker Compose | Local development and evaluation | [`docker/README.md`](docker/README.md) |
| Docker Hub images | `wamarobert/federated-catalogue-server`, `-portal`, `-fuseki` (amd64, arm64) | [`docker/README.md`](docker/README.md#published-images-docker-hub) |
| Kubernetes (Helm) | Shared and production environments | [`deployment/helm/fc-service/README.md`](deployment/helm/fc-service/README.md) |
| Kubernetes, hardened (UMU) | Production template: secrets, network policies, hardened realm, operations | [`examples/umu/deployment/DEPLOYMENT.md`](examples/umu/deployment/DEPLOYMENT.md) |

The Keycloak realm name is configurable with `KEYCLOAK_REALM` (default `federated-catalogue-realm`;
older installations can keep `gaia-x`). See the
[operator guide](docs/operator-guide.md#keycloak-realm-configuration).

---

## Contributing, security and support

- **Contributing:** see [`CONTRIBUTING.md`](CONTRIBUTING.md) and the
  [Code of Conduct](CODE_OF_CONDUCT.md). Changes meant for the upstream project need a signed
  [Eclipse Contributor Agreement](https://www.eclipse.org/legal/ECA.php).
- **Security:** do not open public issues for vulnerabilities; see [`SECURITY.md`](SECURITY.md).
- **Questions and bugs:** open an issue in this repository using the provided templates. Issues
  that also affect upstream belong in the
  [upstream tracker](https://github.com/eclipse-xfsc/federated-catalogue/issues).

---

## License and acknowledgements

Licensed under the [Apache License 2.0](LICENSE); see [`NOTICE.md`](NOTICE.md) for third-party
notices.

The Federated Catalogue originated as the reference implementation of
[Gaia-X Federation Services Lot 5 — Core Catalogue Features](https://www.gxfs.eu/core-catalogue-features/)
and is developed by the [Eclipse XFSC](https://projects.eclipse.org/projects/technology.xfsc)
community; see [`CONTRIBUTORS.md`](CONTRIBUTORS.md). The UMU reference model and the changes listed
in [`CHANGELOG.md`](CHANGELOG.md) were built by Robert Bakyayita.
