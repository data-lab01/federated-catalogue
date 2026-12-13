# Federated Catalogue: adapting the model to another organisation

The Uganda Martyrs University (UMU) model in [`examples/umu/`](../examples/umu/README.md) is a
complete Federated Catalogue setup for one organisation:

- participant record
- services and resources
- role-based accounts
- access-control tests
- portal branding
- production deployment model

This guide turns it into the same setup for another university or company.

Built by Robert Bakyayita.

---

## 1. Generate the model

```bash
examples/new-organisation.sh \
  --slug acme \
  --short ACME \
  --name "Acme Institute of Technology" \
  --domain acme.ac.ke
```

| Option | Used for | Example |
|---|---|---|
| `--slug` | Folder, Spring profile, Helm names (lower case) | `acme` |
| `--short` | Portal name ("ACME Federated Catalogue") and short references | `ACME` |
| `--name` | Legal name in the participant record and footer | `Acme Institute of Technology` |
| `--domain` | The organisation's DID `did:web:<domain>`, record IRIs, account emails | `acme.ac.ke` |

The script copies the UMU model and rewrites every identifier. It does not change UMU's files.

| Created | Contents |
|---|---|
| `examples/acme/` | Credentials, `seed.sh`, `start-local.sh`, tests, deployment model, regenerated Keycloak realm |
| `fc-demo-portal/src/main/resources/application-acme.yml` | Portal branding profile with placeholder colours |

It then lists the organisation-specific text it could not rewrite safely, such as campuses,
place names, programmes and descriptions. Re-run with `--force` to start over.

## 2. Make the content yours

The generator changes names, not facts. Review these files before anyone sees the catalogue:

| File | Change |
|---|---|
| `credentials/01-participant-<slug>.json` | Legal name, registration number, address, country, description |
| `credentials/02…06-service-*.json` | The services you actually offer, or delete the files you don't need |
| `credentials/07…10-resource-*.json` | Your data centres, software, data products |
| `seed.sh` → `PERSONAS` | Accounts: `key\|First\|Last\|Title\|ROLES\|records they publish` |
| `application-<slug>.yml` | Official colours, logo (`static/images/`), support link |
| `deployment/values-<slug>.yaml` | Host names, image registry, sizing |

**For a company** rather than a university:

- Replace the university services (student information system, e-learning, library, award
  verification) with the company's products or data services.
- Replace the persona titles (Registrar, Librarian, …) with company roles.
- Keep the role sets.

When you add, rename or remove records or personas, update the counts in `tests/access-control.hurl`.
They are the `count ==` and `n.value ==` assertions (10 records, 7 programmes).

## 3. Run it locally

```bash
echo "PORTAL_PROFILE=acme" >> docker/local.env
examples/acme/start-local.sh --rebuild     # rebuild packages the new branding profile
examples/acme/tests/run.sh                 # expect 50 requests, 0 failures
```

Open http://localhost:8000. The portal now shows the new name and footer, and
http://localhost:8000/branding returns them.

Several organisations can share one catalogue: each model only touches records under its own
domain, and its tests count only its own records. This was tested with UMU and a generated ACME
model loaded together: both suites passed 50/50.

To switch the portal back, remove the `PORTAL_PROFILE` line from `docker/local.env` (UMU is the
default in `dev.env`) and run `start-local.sh` again.

## 4. Administration

The administrative chain is the same for every organisation. See [administration](administration.md):

1. The system administrator secures Keycloak.
2. The catalogue administrator registers the participant.
3. The participant administrator (`ict.director@…`) and user administrator
   (`identity.officer@…`) manage the organisation's accounts.

`seed.sh` performs steps 3 to 5 of the setup flow for you.

## 5. Deploy

Follow `examples/<slug>/deployment/DEPLOYMENT.md`. It covers:

- the regenerated realm, with strict password policy, lockout and 5-minute tokens
- the Helm values file
- the install script, which generates every secret
- network policies

Change the host names first. The generator proposes `catalogue.<domain>`, which needs DNS and a
TLS certificate.

## 6. Remove an organisation's data

To take a test organisation out of a running catalogue, sign in as a catalogue administrator and:

1. Delete its records: `DELETE /assets/by-id/{id}` for each record IRI.
2. Delete its users: `DELETE /users/{id}` for users with its `participantId`.
3. Delete the participant: `DELETE /participants/{did}`.

Then delete `examples/<slug>/` and `application-<slug>.yml`.
