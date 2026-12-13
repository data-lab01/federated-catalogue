# CI / CD

This service uses GitHub Actions. The authoritative workflow definitions live in `.github/workflows/` and are visible on
GitHub:

https://github.com/eclipse-xfsc/federated-catalogue/actions

| Workflow     | File                                 | Purpose                                 |
|--------------|--------------------------------------|-----------------------------------------|
| Maven build  | `.github/workflows/maven.yml`        | Compile and run unit tests on push / PR |
| Docker build | `.github/workflows/docker-build.yml` | Build and publish container images      |
| SBOM         | `.github/workflows/sbom.yml`         | Generate Software Bill of Materials     |
| Eclipse Dash | `.github/workflows/eclipse-dash.yml` | License compliance check (Eclipse Dash) |
| Publish      | `.github/workflows/publish.yml`      | Publish release artifacts               |
| Security scan | `.github/workflows/security-scan.yml` | Dependency and image vulnerability scan (OSV-Scanner, Grype); on release, schedule or manual |
| Vendored assets | `.github/workflows/vendored-assets-scan.yml` | Checks the inventory and licences of vendored front-end assets (`fc-tools/scan-vendored-assets.sh`) |
| Dependabot   | `.github/dependabot.yml`             | Weekly updates for Maven dependencies and GitHub Actions |

Workflow runs, logs, and status badges are the source of truth — this file is a pointer.

**Forks.** Several workflows call shared workflows of the `eclipse-xfsc` organisation or publish to
its registries, and need that organisation's secrets. In a fork they may be skipped or fail; run
the equivalent checks locally (`mvn test`, `examples/umu/tests/run.sh`) before opening a pull request.
