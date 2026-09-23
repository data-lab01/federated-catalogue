# FC Stack — working state

## Ports
- Portal:   http://localhost:8000
- Server:   http://localhost:8087
- Keycloak: http://key-server:8090
- Postgres: localhost:5433
- Fuseki:   http://localhost:3330
- Neo4j:    http://localhost:7474

## Keycloak
- realm: federated-catalogue-realm
- client_id: federated-catalogue
- secret: CHANGE_ME
- admin: admin/admin
- user: robert / REDACTED-PASSWORD
- roles: ADMIN_ALL, Ro-MU-CA

## Trust framework
- ENABLED_TRUST_FRAMEWORKS=gaia-x
- bundle: docker/trustframeworks/gaia-x-2511/
- framework.yaml has: family: gaia-x, profile: gaia-x-2511, validation_type: SHACL,
  shapes: [shapes/trustframework-shapes.jsonld]
- shapes URL: https://registry.lab.gaia-x.eu/v1/api/trusted-shape-registry/v1/shapes/

## Open issue
- semantic validator says: unexpected credential type: [gx:LegalParticipant]
- admin API shows baseClasses: Participant, ServiceOffering, Resource
- workaround: use @type "gx:Participant" instead