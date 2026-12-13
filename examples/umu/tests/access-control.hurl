# UMU role-based access-control suite
#
# Executes the test plan in ../TEST-PLAN.md against a seeded stack (run ../seed.sh first).
# Every request is a test case; the ID in each comment matches the plan.
#
#   hurl --variables-file local.env --test access-control.hurl
#
# Leaves no data behind: the only asset it creates is deleted again in PUB-07.

# =============================================================================================
# AUTH — authentication
# =============================================================================================

# AUTH-01  Every UMU account can sign in (one token per persona, reused below)
POST {{kcUrl}}/realms/{{realm}}/protocol/openid-connect/token
[FormParams]
grant_type: password
client_id: {{clientId}}
client_secret: {{clientSecret}}
username: ict.director@{{emailDomain}}
password: {{accountPassword}}
HTTP 200
[Captures]
ict_token: jsonpath "$.access_token"

POST {{kcUrl}}/realms/{{realm}}/protocol/openid-connect/token
[FormParams]
grant_type: password
client_id: {{clientId}}
client_secret: {{clientSecret}}
username: identity.officer@{{emailDomain}}
password: {{accountPassword}}
HTTP 200
[Captures]
idm_token: jsonpath "$.access_token"

POST {{kcUrl}}/realms/{{realm}}/protocol/openid-connect/token
[FormParams]
grant_type: password
client_id: {{clientId}}
client_secret: {{clientSecret}}
username: registrar@{{emailDomain}}
password: {{accountPassword}}
HTTP 200
[Captures]
reg_token: jsonpath "$.access_token"

POST {{kcUrl}}/realms/{{realm}}/protocol/openid-connect/token
[FormParams]
grant_type: password
client_id: {{clientId}}
client_secret: {{clientSecret}}
username: librarian@{{emailDomain}}
password: {{accountPassword}}
HTTP 200
[Captures]
lib_token: jsonpath "$.access_token"

POST {{kcUrl}}/realms/{{realm}}/protocol/openid-connect/token
[FormParams]
grant_type: password
client_id: {{clientId}}
client_secret: {{clientSecret}}
username: research.director@{{emailDomain}}
password: {{accountPassword}}
HTTP 200
[Captures]
res_token: jsonpath "$.access_token"

POST {{kcUrl}}/realms/{{realm}}/protocol/openid-connect/token
[FormParams]
grant_type: password
client_id: {{clientId}}
client_secret: {{clientSecret}}
username: quality.assurance@{{emailDomain}}
password: {{accountPassword}}
HTTP 200
[Captures]
qa_token: jsonpath "$.access_token"

POST {{kcUrl}}/realms/{{realm}}/protocol/openid-connect/token
[FormParams]
grant_type: password
client_id: {{clientId}}
client_secret: {{clientSecret}}
username: student@{{emailDomain}}
password: {{accountPassword}}
HTTP 200
[Captures]
stu_token: jsonpath "$.access_token"

# AUTH-02  A wrong password is rejected
POST {{kcUrl}}/realms/{{realm}}/protocol/openid-connect/token
[FormParams]
grant_type: password
client_id: {{clientId}}
client_secret: {{clientSecret}}
username: student@{{emailDomain}}
password: not-the-password
HTTP 401

# AUTH-03  The catalogue refuses requests without a token
GET {{baseUrl}}/assets
HTTP 401

# AUTH-04  The catalogue refuses a forged token
GET {{baseUrl}}/assets
Authorization: Bearer eyJhbGciOiJIUzI1NiJ9.eyJzdWIiOiJmb3JnZWQifQ.c2lnbmF0dXJl
HTTP 401

# =============================================================================================
# READ — catalogue discovery
# =============================================================================================

# READ-01  The student can browse the catalogue
GET {{baseUrl}}/assets?limit=50
Authorization: Bearer {{stu_token}}
HTTP 200
[Asserts]
jsonpath "$.totalCount" >= 10

# READ-02  The student can open a UMU service
GET {{baseUrl}}/assets/https%3A%2F%2Fumu.ac.ug%2Fcatalogue%2Fservices%2Flibrary
Authorization: Bearer {{stu_token}}
HTTP 200

# READ-03  The auditor can open a resource published by another unit
GET {{baseUrl}}/assets/https%3A%2F%2Fumu.ac.ug%2Fcatalogue%2Fresources%2Fprogrammes-2026-2027
Authorization: Bearer {{qa_token}}
HTTP 200

# =============================================================================================
# DATA — data integrity of the seeded model
# =============================================================================================

# DATA-01  All 10 UMU assets (participant + 5 services + 4 resources) are indexed in the graph
POST {{baseUrl}}/query
Authorization: Bearer {{qa_token}}
Content-Type: application/sparql-query
Accept: application/sparql-results+json
```
SELECT (COUNT(DISTINCT ?cs) AS ?n) WHERE {
  <<( ?s ?p ?o )>> <https://www.w3.org/2018/credentials#credentialSubject> ?cs .
  FILTER(STR(?cs) = "did:web:umu.ac.ug"
      || STRSTARTS(STR(?cs), "https://umu.ac.ug/catalogue/services/")
      || STRSTARTS(STR(?cs), "https://umu.ac.ug/catalogue/resources/"))
}
```
HTTP 200
[Asserts]
jsonpath "$.results.bindings[0].n.value" == "10"

# DATA-02  Nested programme data is queryable: 7 programmes, each with its faculty
POST {{baseUrl}}/query
Authorization: Bearer {{qa_token}}
Content-Type: application/sparql-query
Accept: application/sparql-results+json
```
PREFIX s: <http://schema.org/>
SELECT ?programme ?faculty WHERE {
  <<( <https://umu.ac.ug/catalogue/resources/programmes-2026-2027> s:hasPart ?p )>> ?x ?y .
  <<( ?p a s:EducationalOccupationalProgram )>> ?a ?b .
  <<( ?p s:name ?programme )>> ?c ?d .
  <<( ?p s:provider ?f )>> ?e ?g .
  <<( ?f s:name ?faculty )>> ?h ?i .
}
```
HTTP 200
[Asserts]
jsonpath "$.results.bindings" count == 7

# DATA-03  Services link to the resources they run on (service -> software -> data centre)
POST {{baseUrl}}/query
Authorization: Bearer {{qa_token}}
Content-Type: application/sparql-query
Accept: application/sparql-results+json
```
PREFIX gx: <https://w3id.org/gaia-x/2511#>
SELECT ?dc WHERE {
  <<( <https://umu.ac.ug/catalogue/services/student-information-system> gx:aggregationOfResources ?sw )>> ?a ?b .
  <<( ?sw gx:hostedOn ?dc )>> ?c ?d .
}
```
HTTP 200
[Asserts]
jsonpath "$.results.bindings[0].dc.value" == "https://umu.ac.ug/catalogue/resources/nkozi-data-centre"

# =============================================================================================
# PUB — publishing and asset lifecycle
# =============================================================================================

# PUB-01  The registrar publishes a new record (a VC 2.0 credential, so it keeps its own ID)
POST {{baseUrl}}/assets
Authorization: Bearer {{reg_token}}
Content-Type: application/json
```
{"@context": ["https://www.w3.org/ns/credentials/v2"], "type": ["VerifiablePresentation"],
 "@id": "https://umu.ac.ug/catalogue/qa-probe/{{probeId}}/presentation", "holder": "did:web:umu.ac.ug",
 "verifiableCredential": [{"@context": ["https://www.w3.org/ns/credentials/v2"], "type": ["VerifiableCredential"],
   "@id": "https://umu.ac.ug/catalogue/qa-probe/{{probeId}}/credential-v1", "issuer": "did:web:umu.ac.ug",
   "validFrom": "2026-12-12T00:00:00Z",
   "credentialSubject": {"@context": {"gx": "https://w3id.org/gaia-x/2511#", "s": "http://schema.org/"},
     "@id": "https://umu.ac.ug/catalogue/qa-probe/{{probeId}}", "@type": "gx:DataProduct",
     "s:name": "Access-control probe (deleted by PUB-07)", "s:version": "1"}}]}
```
HTTP 201
[Captures]
probe_hash: jsonpath "$.assetHash"
[Asserts]
jsonpath "$.id" == "https://umu.ac.ug/catalogue/qa-probe/{{probeId}}"

# PUB-02  The registrar publishes a revised version: same ID, new version, previous one superseded
POST {{baseUrl}}/assets
Authorization: Bearer {{reg_token}}
Content-Type: application/json
```
{"@context": ["https://www.w3.org/ns/credentials/v2"], "type": ["VerifiablePresentation"],
 "@id": "https://umu.ac.ug/catalogue/qa-probe/{{probeId}}/presentation", "holder": "did:web:umu.ac.ug",
 "verifiableCredential": [{"@context": ["https://www.w3.org/ns/credentials/v2"], "type": ["VerifiableCredential"],
   "@id": "https://umu.ac.ug/catalogue/qa-probe/{{probeId}}/credential-v2", "issuer": "did:web:umu.ac.ug",
   "validFrom": "2026-12-12T00:00:00Z",
   "credentialSubject": {"@context": {"gx": "https://w3id.org/gaia-x/2511#", "s": "http://schema.org/"},
     "@id": "https://umu.ac.ug/catalogue/qa-probe/{{probeId}}", "@type": "gx:DataProduct",
     "s:name": "Access-control probe (deleted by PUB-07)", "s:version": "2"}}]}
```
HTTP 201
[Captures]
probe_hash_v2: jsonpath "$.assetHash"
[Asserts]
jsonpath "$.id" == "https://umu.ac.ug/catalogue/qa-probe/{{probeId}}"
jsonpath "$.assetHash" != {{probe_hash}}

GET {{baseUrl}}/assets/https%3A%2F%2Fumu.ac.ug%2Fcatalogue%2Fqa-probe%2F{{probeId}}/versions
Authorization: Bearer {{reg_token}}
HTTP 200
[Asserts]
jsonpath "$.total" == 2
jsonpath "$.versions[?(@.isCurrent==true)].version" == 2
jsonpath "$.versions[?(@.version==1)].status" == "deprecated"

# PUB-03  The student cannot publish
POST {{baseUrl}}/assets
Authorization: Bearer {{stu_token}}
Content-Type: application/json
```
{"@context": {"s": "http://schema.org/"}, "@id": "https://umu.ac.ug/catalogue/qa-probe/student", "s:name": "x"}
```
HTTP 403

# PUB-04  The auditor cannot publish
POST {{baseUrl}}/assets
Authorization: Bearer {{qa_token}}
Content-Type: application/json
```
{"@context": {"s": "http://schema.org/"}, "@id": "https://umu.ac.ug/catalogue/qa-probe/auditor", "s:name": "x"}
```
HTTP 403

# PUB-05  The registrar cannot delete (no delete permission, not even for own records)
DELETE {{baseUrl}}/assets/{{probe_hash_v2}}
Authorization: Bearer {{reg_token}}
HTTP 403

# PUB-06  The librarian cannot delete a record owned by the registry
DELETE {{baseUrl}}/assets/{{probe_hash_v2}}
Authorization: Bearer {{lib_token}}
HTTP 403

# PUB-07  The ICT Director (participant administrator) can delete it — cleans up the probe
DELETE {{baseUrl}}/assets/{{probe_hash_v2}}
Authorization: Bearer {{ict_token}}
HTTP 200

DELETE {{baseUrl}}/assets/{{probe_hash}}
Authorization: Bearer {{ict_token}}
HTTP *
[Asserts]
status < 500

# PUB-08  Malformed JSON is rejected, not stored
POST {{baseUrl}}/assets
Authorization: Bearer {{reg_token}}
Content-Type: application/json
```
{"@context": {"s": "http://schema.org/"}, "s:name": "broken"
```
HTTP 400

# =============================================================================================
# QRY — graph queries
# =============================================================================================

# QRY-01  The registrar can query the graph
POST {{baseUrl}}/query
Authorization: Bearer {{reg_token}}
Content-Type: application/sparql-query
Accept: application/sparql-results+json
```
SELECT ?s WHERE { <<( ?s ?p ?o )>> ?a ?b } LIMIT 1
```
HTTP 200

# QRY-02  The student cannot query the graph
POST {{baseUrl}}/query
Authorization: Bearer {{stu_token}}
Content-Type: application/sparql-query
```
SELECT ?s WHERE { ?s ?p ?o } LIMIT 1
```
HTTP 403

# QRY-03  The librarian cannot query the graph (role not granted)
POST {{baseUrl}}/query
Authorization: Bearer {{lib_token}}
Content-Type: application/sparql-query
```
SELECT ?s WHERE { ?s ?p ?o } LIMIT 1
```
HTTP 403

# QRY-04  An update statement through the query API is refused ...
POST {{baseUrl}}/query
Authorization: Bearer {{qa_token}}
Content-Type: application/sparql-query
```
DROP ALL
```
HTTP 400
[Asserts]
jsonpath "$.message" contains "updates are not allowed"

# QRY-05  ... and the graph is intact afterwards
POST {{baseUrl}}/query
Authorization: Bearer {{qa_token}}
Content-Type: application/sparql-query
Accept: application/sparql-results+json
```
SELECT (COUNT(DISTINCT ?cs) AS ?n) WHERE {
  <<( ?s ?p ?o )>> <https://www.w3.org/2018/credentials#credentialSubject> ?cs .
  FILTER(STR(?cs) = "did:web:umu.ac.ug"
      || STRSTARTS(STR(?cs), "https://umu.ac.ug/catalogue/services/")
      || STRSTARTS(STR(?cs), "https://umu.ac.ug/catalogue/resources/"))
}
```
HTTP 200
[Asserts]
jsonpath "$.results.bindings[0].n.value" == "10"

# =============================================================================================
# USR — account and role management
# =============================================================================================

# USR-01  The identity officer can list UMU accounts (and we capture the IDs used below)
GET {{baseUrl}}/participants/did%3Aweb%3Aumu.ac.ug/users
Authorization: Bearer {{idm_token}}
HTTP 200
[Asserts]
jsonpath "$.totalCount" == 7
[Captures]
registrar_id: jsonpath "$.items[?(@.email=='registrar@{{emailDomain}}')].id"
student_id: jsonpath "$.items[?(@.email=='student@{{emailDomain}}')].id"

# USR-02  The registrar cannot list accounts
GET {{baseUrl}}/users
Authorization: Bearer {{reg_token}}
HTTP 403

# USR-03  The student cannot list accounts
GET {{baseUrl}}/participants/did%3Aweb%3Aumu.ac.ug/users
Authorization: Bearer {{stu_token}}
HTTP 403

# USR-04  The registrar cannot grant themselves platform admin (privilege-escalation regression)
PUT {{baseUrl}}/users/{{registrar_id}}/roles
Authorization: Bearer {{reg_token}}
Content-Type: application/json
```
["ADMIN_ALL"]
```
HTTP 403

# USR-05  The registrar cannot even read role assignments
GET {{baseUrl}}/users/{{registrar_id}}/roles
Authorization: Bearer {{reg_token}}
HTTP 403

# USR-06  The identity officer cannot grant platform admin
PUT {{baseUrl}}/users/{{registrar_id}}/roles
Authorization: Bearer {{idm_token}}
Content-Type: application/json
```
["ADMIN_ALL"]
```
HTTP 403

# USR-07  The identity officer cannot appoint a participant administrator
PUT {{baseUrl}}/users/{{student_id}}/roles
Authorization: Bearer {{idm_token}}
Content-Type: application/json
```
["Ro-MU-A"]
```
HTTP 403

# USR-08  The identity officer cannot grant a permission they do not hold themselves
PUT {{baseUrl}}/users/{{student_id}}/roles
Authorization: Bearer {{idm_token}}
Content-Type: application/json
```
["ASSET_CREATE"]
```
HTTP 403

# USR-09  The identity officer can grant a permission they hold (re-applies the student's own role)
PUT {{baseUrl}}/users/{{student_id}}/roles
Authorization: Bearer {{idm_token}}
Content-Type: application/json
```
["ASSET_READ"]
```
HTTP 200
[Asserts]
jsonpath "$.roleIds" count == 1
jsonpath "$.roleIds[0]" == "ASSET_READ"

# USR-10  Even the ICT Director (participant admin) cannot grant platform admin
PUT {{baseUrl}}/users/{{registrar_id}}/roles
Authorization: Bearer {{ict_token}}
Content-Type: application/json
```
["ADMIN_ALL"]
```
HTTP 403

# =============================================================================================
# PAR / ADM — participant and platform administration
# =============================================================================================

# PAR-01  The ICT Director can view the UMU participant record
GET {{baseUrl}}/participants/did%3Aweb%3Aumu.ac.ug
Authorization: Bearer {{ict_token}}
HTTP 200
[Asserts]
jsonpath "$.id" == "did:web:umu.ac.ug"

# PAR-02  The ICT Director cannot register other participants (catalogue-operator only)
POST {{baseUrl}}/participants
Authorization: Bearer {{ict_token}}
Content-Type: application/json
```
{}
```
HTTP 403

# PAR-03  The student cannot list participants
GET {{baseUrl}}/participants
Authorization: Bearer {{stu_token}}
HTTP 403

# ADM-01  No UMU persona reaches the platform admin dashboard — ICT Director
GET {{baseUrl}}/admin/stats
Authorization: Bearer {{ict_token}}
HTTP 403

# ADM-02  — auditor
GET {{baseUrl}}/admin/health
Authorization: Bearer {{qa_token}}
HTTP 403

# ADM-03  No UMU persona can switch the graph backend
POST {{baseUrl}}/admin/graph-database/switch
Authorization: Bearer {{ict_token}}
Content-Type: application/json
```
{"backend": "neo4j"}
```
HTTP 403

# ADM-04  No UMU persona can change trust-framework settings
PATCH {{baseUrl}}/admin/trust-frameworks/gaia-x
Authorization: Bearer {{ict_token}}
Content-Type: application/json
```
{"enabled": false}
```
HTTP 403

# ADM-05  The research director can read schemas but cannot add one
POST {{baseUrl}}/schemas
Authorization: Bearer {{res_token}}
Content-Type: text/turtle
```
@prefix ex: <http://example.org/> . ex:A a <http://www.w3.org/2002/07/owl#Class> .
```
HTTP 403

GET {{baseUrl}}/schemas
Authorization: Bearer {{res_token}}
HTTP 200
