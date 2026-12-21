# F-STOCKAGE-038 : API, modifier un stockage S3. Adresse retirée (Q-STOCKAGE-007, RG-STOCKAGE-042, cas S54) : une
# modification avec une adresse S3 vide est refusée, 400 sur s3.connection.address ; les anciens réglages restent et le
# stockage reste « running ». Sans droit (essai obligatoire) : un utilisateur qui lit les stockages sans pouvoir les
# modifier (hangar-blobstores-read) reçoit 403 auth.forbidden ; rien ne change.
POST {{base}}/api/v1/session
{"username": "{{utilisateur}}", "password": "{{mot_de_passe}}"}
HTTP 200
[Captures]
xsrf: cookie "XSRF-TOKEN"
[Asserts]
jsonpath "$.authenticated" == true

POST {{base}}/api/v1/storages
X-XSRF-TOKEN: {{xsrf}}
{ "kind": "s3", "name": "p38-{{newUuid}}", "usageAlert": null,
  "s3": { "region": "DEFAULT", "bucket": "preuve-s3", "prefix": "p38-{{newUuid}}",
          "credentials": { "accessKeyId": "{{s3_cle}}", "secretAccessKey": "{{s3_secret}}" },
          "connection": { "address": "http://minio:9000", "pathStyle": true } } }
HTTP 201
[Captures]
nom: jsonpath "$.name"
prefixe: jsonpath "$.s3.prefix"
[Asserts]
jsonpath "$.status" == "running"

# En marche sur les deux instances (relecture de la configuration, moins d'une seconde).
GET {{base}}/api/v1/storages/{{nom}}
[Options]
retry: 10
retry-interval: 500
HTTP 200
[Asserts]
jsonpath "$.status" == "running"

GET {{base}}/api/v1/storages/{{nom}}
[Options]
retry: 10
retry-interval: 500
HTTP 200
[Asserts]
jsonpath "$.status" == "running"

PUT {{base}}/api/v1/storages/{{nom}}
X-XSRF-TOKEN: {{xsrf}}
{ "kind": "s3", "usageAlert": { "kind": "usedSpace", "limitBytes": 104857600 },
  "s3": { "region": "DEFAULT", "bucket": "preuve-s3", "prefix": "{{prefixe}}",
          "credentials": { "accessKeyId": "{{s3_cle}}", "secretAccessKey": "********" },
          "connection": { "address": "", "pathStyle": true } } }
HTTP 400
[Asserts]
jsonpath "$.code" == "request.invalid"
jsonpath "$.errors[0].field" == "s3.connection.address"
jsonpath "$.errors[0].code" == "stockage.s3.address.required"
jsonpath "$.errors[0].message" == "S3 address is required."

GET {{base}}/api/v1/storages/{{nom}}
HTTP 200
[Asserts]
jsonpath "$.status" == "running"
jsonpath "$.s3.connection.address" == "http://minio:9000"
jsonpath "$.usageAlert" == null

GET {{base}}/api/v1/storages/{{nom}}
HTTP 200
[Asserts]
jsonpath "$.status" == "running"
jsonpath "$.s3.connection.address" == "http://minio:9000"

POST {{base}}/api/v1/security/roles
X-XSRF-TOKEN: {{xsrf}}
{"id": "preuve-lecture-st-{{newUuid}}", "name": "Preuve lecture stockages {{newUuid}}", "description": "Preuve", "source": "local", "privileges": ["hangar-blobstores-read", "hangar-blobstores-create"], "roles": []}
HTTP 201
[Captures]
r: jsonpath "$.id"

POST {{base}}/api/v1/security/local-users
X-XSRF-TOKEN: {{xsrf}}
{"userId": "preuve-{{newUuid}}", "firstName": "Preuve", "lastName": "Lecture", "email": "preuve-lecture@example.org", "status": "active", "password": "preuve-preuve-lecture", "roles": ["{{r}}"]}
HTTP 201
[Captures]
u: jsonpath "$.userId"

GET {{base}}/api/v1/storages/{{nom}}
[BasicAuth]
{{u}}: preuve-preuve-lecture
HTTP 200
[Asserts]
jsonpath "$.name" == "{{nom}}"

PUT {{base}}/api/v1/storages/{{nom}}
[BasicAuth]
{{u}}: preuve-preuve-lecture
{ "kind": "s3", "usageAlert": { "kind": "usedSpace", "limitBytes": 104857600 },
  "s3": { "region": "DEFAULT", "bucket": "preuve-s3", "prefix": "{{prefixe}}",
          "credentials": { "accessKeyId": "{{s3_cle}}", "secretAccessKey": "********" },
          "connection": { "address": "http://minio:9000", "pathStyle": true } } }
HTTP 403
[Asserts]
jsonpath "$.code" == "auth.forbidden"

DELETE {{base}}/api/v1/storages/{{nom}}
[BasicAuth]
{{u}}: preuve-preuve-lecture
HTTP 403
[Asserts]
jsonpath "$.code" == "auth.forbidden"

GET {{base}}/api/v1/storages/{{nom}}
HTTP 200
[Asserts]
jsonpath "$.usageAlert" == null
jsonpath "$.status" == "running"

DELETE {{base}}/api/v1/storages/{{nom}}
X-XSRF-TOKEN: {{xsrf}}
HTTP 204
[Asserts]
bytes count == 0

DELETE {{base}}/api/v1/security/users/local/{{u}}
X-XSRF-TOKEN: {{xsrf}}
HTTP 204
[Asserts]
bytes count == 0
