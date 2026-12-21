# F-STOCKAGE-037 : API, créer un stockage S3. Adresse S3 obligatoire (Q-STOCKAGE-007, RG-STOCKAGE-042, cas S13) : sans
# connexion, 400 sur le champ s3.connection.address, rien d'enregistré. Sans droit (essai obligatoire) : un utilisateur qui
# n'a que la lecture des stockages (hangar-blobstores-read) reçoit 403 auth.forbidden et rien n'est créé ; sans identifiants,
# 401, ou 403 quand l'accès invité est activé (démonstration). Avec hangar-blobstores-create, le même utilisateur crée le stockage (201).
POST {{base}}/api/v1/session
{"username": "{{utilisateur}}", "password": "{{mot_de_passe}}"}
HTTP 200
[Captures]
xsrf: cookie "XSRF-TOKEN"
[Asserts]
jsonpath "$.authenticated" == true

POST {{base}}/api/v1/storages
X-XSRF-TOKEN: {{xsrf}}
{ "kind": "s3", "name": "p37-sans-adresse", "usageAlert": null,
  "s3": { "region": "DEFAULT", "bucket": "hangar-ex4",
          "credentials": { "accessKeyId": "{{s3_cle}}", "secretAccessKey": "{{s3_secret}}" } } }
HTTP 400
[Asserts]
jsonpath "$.errors[0].field" == "s3.connection.address"
jsonpath "$.errors[0].code" == "stockage.s3.address.required"
jsonpath "$.errors[0].message" == "S3 address is required."

GET {{base}}/api/v1/storages/p37-sans-adresse
HTTP 404
[Asserts]
bytes count >= 0

POST {{base}}/api/v1/security/roles
X-XSRF-TOKEN: {{xsrf}}
{"id": "preuve-lecture-st-{{newUuid}}", "name": "Preuve lecture stockages {{newUuid}}", "description": "Preuve", "source": "local", "privileges": ["hangar-blobstores-read"], "roles": []}
HTTP 201
[Captures]
r_lecture: jsonpath "$.id"

POST {{base}}/api/v1/security/roles
X-XSRF-TOKEN: {{xsrf}}
{"id": "preuve-creation-st-{{newUuid}}", "name": "Preuve création stockages {{newUuid}}", "description": "Preuve", "source": "local", "privileges": ["hangar-blobstores-create"], "roles": []}
HTTP 201
[Captures]
r_creation: jsonpath "$.id"

POST {{base}}/api/v1/security/local-users
X-XSRF-TOKEN: {{xsrf}}
{"userId": "preuve-{{newUuid}}", "firstName": "Preuve", "lastName": "Lecture", "email": "preuve-lecture@example.org", "status": "active", "password": "preuve-preuve-lecture", "roles": ["{{r_lecture}}"]}
HTTP 201
[Captures]
u: jsonpath "$.userId"
v: jsonpath "$.version"

GET {{base}}/api/v1/storages
[BasicAuth]
{{u}}: preuve-preuve-lecture
HTTP 200
[Asserts]
jsonpath "$.items[?(@.name == 'default')]" count == 1

POST {{base}}/api/v1/storages
[BasicAuth]
{{u}}: preuve-preuve-lecture
{ "kind": "s3", "name": "p37-sans-droit", "usageAlert": null,
  "s3": { "region": "DEFAULT", "bucket": "preuve-s3", "prefix": "p37-sans-droit",
          "credentials": { "accessKeyId": "{{s3_cle}}", "secretAccessKey": "{{s3_secret}}" },
          "connection": { "address": "http://minio:9000", "pathStyle": true } } }
HTTP 403
[Asserts]
jsonpath "$.code" == "auth.forbidden"

POST {{base}}/api/v1/storages
{ "kind": "s3", "name": "p37-sans-droit", "usageAlert": null,
  "s3": { "region": "DEFAULT", "bucket": "preuve-s3", "prefix": "p37-sans-droit",
          "credentials": { "accessKeyId": "{{s3_cle}}", "secretAccessKey": "{{s3_secret}}" },
          "connection": { "address": "http://minio:9000", "pathStyle": true } } }
HTTP *
[Asserts]
status >= 401
status <= 403
status != 402

GET {{base}}/api/v1/storages/p37-sans-droit
HTTP 404
[Asserts]
bytes count >= 0

PUT {{base}}/api/v1/security/local-users/{{u}}
X-XSRF-TOKEN: {{xsrf}}
{"userId": "{{u}}", "firstName": "Preuve", "lastName": "Lecture", "email": "preuve-lecture@example.org", "status": "active", "roles": ["{{r_creation}}"], "version": {{v}}}
HTTP 200
[Asserts]
jsonpath "$.roles[0]" == "{{r_creation}}"

POST {{base}}/api/v1/storages
[BasicAuth]
{{u}}: preuve-preuve-lecture
[Options]
retry: 10
retry-interval: 500
{ "kind": "s3", "name": "p37-avec-droit-{{newUuid}}", "usageAlert": null,
  "s3": { "region": "DEFAULT", "bucket": "preuve-s3", "prefix": "p37-avec-droit-{{newUuid}}",
          "credentials": { "accessKeyId": "{{s3_cle}}", "secretAccessKey": "{{s3_secret}}" },
          "connection": { "address": "http://minio:9000", "pathStyle": true } } }
HTTP 201
[Captures]
cree: jsonpath "$.name"
[Asserts]
jsonpath "$.status" == "running"

DELETE {{base}}/api/v1/storages/{{cree}}
X-XSRF-TOKEN: {{xsrf}}
HTTP 204
[Asserts]
bytes count == 0

DELETE {{base}}/api/v1/security/users/local/{{u}}
X-XSRF-TOKEN: {{xsrf}}
HTTP 204
[Asserts]
bytes count == 0
