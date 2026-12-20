# F-STOCKAGE-039 : stockage S3 (MinIO de la pile) : même scénario que F-STOCKAGE-037 (création, lecture masquée, modification, suppression).
# les deux instances ; F-STOCKAGE-039 : relu, clé secrète masquée ; F-STOCKAGE-038 : alerte d'usage modifiée ; supprimé.
# Identifiants MinIO de la pile : variables s3_cle et s3_secret (secret), passées par outils/rejouer-preuves.sh.
POST {{base}}/api/v1/session
{
  "username": "{{utilisateur}}",
  "password": "{{mot_de_passe}}"
}
HTTP 200
[Captures]
xsrf: cookie "XSRF-TOKEN"
[Asserts]
jsonpath "$.authenticated" == true
POST {{base}}/api/v1/storages
X-XSRF-TOKEN: {{xsrf}}
{ "kind": "s3", "name": "p37-{{newUuid}}", "usageAlert": null,
  "s3": { "region": "DEFAULT", "bucket": "preuve-s3", "prefix": "p37-{{newUuid}}",
          "credentials": { "accessKeyId": "{{s3_cle}}", "secretAccessKey": "{{s3_secret}}" },
          "connection": { "address": "http://minio:9000", "pathStyle": true } } }
HTTP 201
[Captures]
nom: jsonpath "$.name"
prefixe: jsonpath "$.s3.prefix"
[Asserts]
jsonpath "$.kind" == "s3"
jsonpath "$.s3.credentials.secretAccessKey" == "********"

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
jsonpath "$.s3.bucket" == "preuve-s3"
jsonpath "$.s3.credentials.secretAccessKey" == "********"
body not contains "{{s3_secret}}"

PUT {{base}}/api/v1/storages/{{nom}}
X-XSRF-TOKEN: {{xsrf}}
{ "kind": "s3", "usageAlert": { "kind": "usedSpace", "limitBytes": 104857600 },
  "s3": { "region": "DEFAULT", "bucket": "preuve-s3", "prefix": "{{prefixe}}",
          "credentials": { "accessKeyId": "{{s3_cle}}", "secretAccessKey": "********" },
          "connection": { "address": "http://minio:9000", "pathStyle": true } } }
HTTP 200
[Asserts]
jsonpath "$.usageAlert.limitBytes" == 104857600

GET {{base}}/api/v1/storages/{{nom}}
[Options]
retry: 10
retry-interval: 500
HTTP 200
[Asserts]
jsonpath "$.status" == "running"

DELETE {{base}}/api/v1/storages/{{nom}}
X-XSRF-TOKEN: {{xsrf}}
HTTP 204
[Asserts]
bytes count == 0
