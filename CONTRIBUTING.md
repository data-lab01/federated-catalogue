# Contributing

Thank you for your interest in contributing to the Eclipse XFSC Federated Catalogue.

> Community leaders may revise this document at any time to reflect the project's evolving needs.

## Eclipse Contributor Agreement

Before any contribution can be accepted, you must electronically sign the
[Eclipse Contributor Agreement (ECA)](https://www.eclipse.org/legal/ECA.php).

The binding criterion is that the commit author's e-mail address matches the e-mail address on your signed ECA. As a
recommended good practice, we encourage (but do not require) signing off your commits:

```
git commit -s -m "Your commit message"
```

The `Signed-off-by` line documents your compliance with the
[Developer Certificate of Origin](https://developercertificate.org/), which the ECA already covers.

## How to contribute

1. **Open an issue** at https://github.com/eclipse-xfsc/federated-catalogue/issues describing the bug, feature, or
   change you intend to make. Wait for maintainer feedback before starting large changes.
2. **Fork** the repository and create a topic branch from `main`.
3. **Implement** your change. Keep the diff focused on a single concern; follow the existing code style; add or update
   tests covering the change.
4. **Run the build and tests locally** before opening a pull request.
5. **Open a pull request** against `main`. Reference the issue, describe what changed and why, and confirm that the
   build is green.

## Development workflow

1. **Run the system locally:** `examples/umu/start-local.sh` (see [`docker/README.md`](docker/README.md)).
2. **Branch** from the default branch: `fix/<short-topic>`, `feat/<short-topic>` or `docs/<short-topic>`.
3. **Test** the modules you touched, and the API suite when behaviour changes:
   ```bash
   mvn test -pl <module> -am
   examples/umu/tests/run.sh
   ```
   A bug fix comes with a test that fails without it.
4. **Commit** with [Conventional Commits](https://www.conventionalcommits.org/): `type(scope): summary`
   in the imperative, wrapped body explaining *why*. Types: `fix`, `feat`, `docs`, `test`, `chore`,
   `refactor`, `build`, `ci`.
5. **Update the docs** you affect, and add an entry to [`CHANGELOG.md`](CHANGELOG.md).
6. **Open a pull request**; the template lists what reviewers check.

**Never commit secrets or personal data.** Machine-specific values go in `docker/local.env`
(git-ignored). See [`SECURITY.md`](SECURITY.md).

## Code of Conduct

This project adheres to the [Contributor Covenant](./CODE_OF_CONDUCT.md). By participating you agree to abide by its
terms.

## License

By contributing, you agree that your contributions are licensed under the [Apache License 2.0](./LICENSE).

## Reporting security issues

Do not file security issues in the public tracker. See [`SECURITY.md`](SECURITY.md).

## Contact

Project page: https://projects.eclipse.org/projects/technology.xfsc
Issues: https://github.com/eclipse-xfsc/federated-catalogue/issues
