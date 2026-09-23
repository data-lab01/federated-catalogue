# Federated Catalogue

The Federated Catalogue is an Eclipse XFSC service that makes assets — metadata descriptions of Providers, their Service
Offerings, and Resources — available to Consumers. It supports verifiable-credential-based onboarding and pluggable
trust-framework validation (Gaia-X Loire and standard JWT-VC formats). The service's role within the Gaia-X / XFSC
ecosystem (system scope and context, building-block view) is described in
the [Architecture Document](https://github.com/eclipse-xfsc/docs/tree/main/federated-catalogue).

This project originated as the Reference Implementation
of [Gaia-X Federation Services Lot 5 — Federated Catalogue / Core Catalogue Features](https://www.gxfs.eu/core-catalogue-features/).

## Installation & Setup

**Kubernetes via the bundled [Helm chart](deployment/helm/fc-service/README.md)** (`deployment/helm/fc-service/`) is
the demo / reference deployment path — it stands up the full stack (fc-service, fc-demo-portal, Keycloak,
PostgreSQL, Fuseki) on a cluster; see the chart's own README for a from-scratch cluster walkthrough.

**Docker Compose is a developer tool**, not a supported deployment: it builds and runs the service locally from a
source checkout for development and testing. See [`docker/README.md`](docker/README.md) for the build & test
procedure.

The Keycloak realm name is configurable via the `KEYCLOAK_REALM` env var (default
`federated-catalogue-realm`). Existing deployments with a pre-existing `gaia-x` realm keep working by setting
`KEYCLOAK_REALM=gaia-x`. See [Keycloak Realm Configuration](docs/operator-guide.md#keycloak-realm-configuration)
in the operator guide for details.

## Getting started — try the API

Walkthrough guide and scenario demos for new users live under [`examples/`](./examples/README.md): how to ingest assets,
query the graph, and exercise admin-UI behaviour switches. The walkthroughs are curl-based and tool-agnostic. Prefer a
GUI? Import [`openapi/fc_openapi.yaml`](./openapi/fc_openapi.yaml) into your favourite OpenAPI client (Bruno, Insomnia,
Postman, …) for a per-endpoint workspace that stays in sync with the spec.

## Documentation

| Topic                                                       | Location                                                                                                       |
|-------------------------------------------------------------|----------------------------------------------------------------------------------------------------------------|
| Architecture, requirements, deployment, ADRs (canonical)    | [Architecture Document](https://github.com/eclipse-xfsc/docs/tree/main/federated-catalogue)                    |
| API reference                                               | [docs/api-docs.md](https://github.com/eclipse-xfsc/federated-catalogue/blob/main/docs/api-docs.md)             |
| Operator guide (trust framework, Loire, credential formats) | [docs/operator-guide.md](https://github.com/eclipse-xfsc/federated-catalogue/blob/main/docs/operator-guide.md) |
| CI / CD workflows                                           | [docs/ci-cd.md](https://github.com/eclipse-xfsc/federated-catalogue/blob/main/docs/ci-cd.md)                   |
| Operator notes (non-canonical)                              | [Wiki](https://github.com/eclipse-xfsc/federated-catalogue/wiki)                                               |
| Issues & support                                            | [GitHub Issues](https://github.com/eclipse-xfsc/federated-catalogue/issues)                                    |
| Releases                                                    | [GitHub Releases](https://github.com/eclipse-xfsc/federated-catalogue/releases)                                |

## Credential support

The catalogue accepts Gaia-X Loire (VC 2.0 JWT) and standard JWT-VC; see
the [Operator Guide](https://github.com/eclipse-xfsc/federated-catalogue/blob/main/docs/operator-guide.md#supported-credential-formats)
for the full matrix and the asset/credential terminology note.

## Contributing & Contact

Contributions are welcome. Please
read [CONTRIBUTING.md](https://github.com/eclipse-xfsc/federated-catalogue/blob/main/CONTRIBUTING.md)
and [CODE_OF_CONDUCT.md](https://github.com/eclipse-xfsc/federated-catalogue/blob/main/CODE_OF_CONDUCT.md) before
opening a pull request. As an Eclipse Foundation project, contributors must sign
the [Eclipse Contributor Agreement (ECA)](https://www.eclipse.org/legal/ECA.php).

Project page: [projects.eclipse.org/projects/technology.xfsc](https://projects.eclipse.org/projects/technology.xfsc).
For technical questions and bug reports, open
an [issue](https://github.com/eclipse-xfsc/federated-catalogue/issues). The full list of contributors is maintained
in [CONTRIBUTORS.md](https://github.com/eclipse-xfsc/federated-catalogue/blob/main/CONTRIBUTORS.md) and the
GitHub [contributor graph](https://github.com/eclipse-xfsc/federated-catalogue/graphs/contributors).

## License

Apache License 2.0 — see [LICENSE](https://github.com/eclipse-xfsc/federated-catalogue/blob/main/LICENSE).

## What to Do Next

Once you're logged in:

1. **Create a participant** — Participants → + Add
2. **Create an asset** — Assets → + Add (JSON-LD self-description)
3. **Verify it** — Assets → select → Verify
4. **Query the catalogue** — Assets → search

Explore further:
- **API docs**: http://localhost:8087/api/docs
- **SPARQL UI**: http://localhost:3330/ds
- **Neo4j browser**: http://localhost:7474 (`neo4j` / `neo12345`)
- **Postgres**: `localhost:5433` (`postgres` / `postgres`)

To exercise the full Gaia-X trust framework, set `ENABLED_TRUST_FRAMEWORKS=gaia-x`
in `dev.env` and recreate `server`.