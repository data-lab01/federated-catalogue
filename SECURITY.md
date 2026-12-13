# Security policy

## Reporting a vulnerability

**Do not report security vulnerabilities in public issues, discussions or pull requests.**

- **Vulnerabilities in the Federated Catalogue itself** (also present upstream): report them to the
  Eclipse Foundation following its [security policy](https://www.eclipse.org/security/), so the
  upstream project can coordinate a fix and disclosure.
- **Vulnerabilities specific to this fork** (for example in `examples/umu/`, the portal branding or the
  deployment model): use GitHub's
  [private vulnerability reporting](https://docs.github.com/en/code-security/security-advisories/guidance-on-reporting-and-writing-information-about-vulnerabilities/privately-reporting-a-security-vulnerability)
  for this repository (**Security → Report a vulnerability**).

Please include the affected version or commit, steps to reproduce, and the impact you observed.
We aim to acknowledge reports within five working days.

## Supported versions

Only the latest commit on the default branch receives fixes.

## Handling secrets

- Never commit passwords, client secrets, tokens or private keys. Machine-specific secrets belong in
  `docker/local.env`, which is git-ignored.
- The credentials in `docker/dev.env`, the `dev` realm and the UMU sample accounts are **development
  values** for local use only.
- If a secret is committed by mistake, treat it as compromised: rotate it first, then remove it.
