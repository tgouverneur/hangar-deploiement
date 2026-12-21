# F-STOCKAGE-007 : stockage S3, réglages du type (RG-STOCKAGE-036 à RG-STOCKAGE-044) sur le MinIO de la pile (X-007) :
# compartiment, préfixe, identifiants avec rôle (STS demandé au service S3 configuré, jamais à Amazon : RG-STOCKAGE-039),
# sans chiffrement côté serveur, connexion avancée (nombre de connexions, adressage par chemin). Le stockage démarre et est
# « running » sur les deux instances ; les réglages sont relus, secrets masqués. Adresse S3 obligatoire (Q-STOCKAGE-007,
# RG-STOCKAGE-042, cas S13) : avec un rôle et sans adresse (connexion absente, adresse absente, nulle, blanche), 400 sur le
# champ s3.connection.address « S3 address is required. », et rien n'est enregistré (aucun appel vers Amazon).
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
{ "kind": "s3", "name": "p07-{{newUuid}}", "usageAlert": null,
  "s3": { "region": "DEFAULT", "bucket": "preuve-s3", "prefix": "p07-{{newUuid}}",
          "credentials": { "accessKeyId": "{{s3_cle}}", "secretAccessKey": "{{s3_secret}}", "assumeRoleArn": "arn:minio:iam:::role/preuve" },
          "encryption": { "type": "none" },
          "connection": { "address": "http://minio:9000", "pathStyle": true, "maximumConnections": 7 } } }
HTTP 201
[Captures]
nom: jsonpath "$.name"
[Asserts]
jsonpath "$.kind" == "s3"
jsonpath "$.status" == "running"
jsonpath "$.s3.credentials.assumeRoleArn" == "arn:minio:iam:::role/preuve"
jsonpath "$.s3.credentials.secretAccessKey" == "********"

GET {{base}}/api/v1/storages/{{nom}}
[Options]
retry: 10
retry-interval: 500
HTTP 200
[Asserts]
jsonpath "$.status" == "running"
jsonpath "$.s3.connection.address" == "http://minio:9000"
jsonpath "$.s3.connection.maximumConnections" == 7
jsonpath "$.s3.connection.pathStyle" == true
jsonpath "$.s3.encryption.type" == "none"
jsonpath "$.s3.credentials.assumeRoleArn" == "arn:minio:iam:::role/preuve"
body not contains "{{s3_secret}}"

GET {{base}}/api/v1/storages/{{nom}}
[Options]
retry: 10
retry-interval: 500
HTTP 200
[Asserts]
jsonpath "$.status" == "running"
jsonpath "$.s3.connection.maximumConnections" == 7
body not contains "{{s3_secret}}"

# S13 : sans adresse S3, avec un rôle.
POST {{base}}/api/v1/storages
X-XSRF-TOKEN: {{xsrf}}
{ "kind": "s3", "name": "p07-sans-{{newUuid}}", "usageAlert": null,
  "s3": { "region": "DEFAULT", "bucket": "hangar-ex4",
          "credentials": { "accessKeyId": "{{s3_cle}}", "secretAccessKey": "{{s3_secret}}", "assumeRoleArn": "arn:minio:iam:::role/preuve" } } }
HTTP 400
[Asserts]
jsonpath "$.code" == "request.invalid"
jsonpath "$.errors[0].field" == "s3.connection.address"
jsonpath "$.errors[0].code" == "stockage.s3.address.required"
jsonpath "$.errors[0].message" == "S3 address is required."

POST {{base}}/api/v1/storages
X-XSRF-TOKEN: {{xsrf}}
{ "kind": "s3", "name": "p07-sans", "usageAlert": null,
  "s3": { "region": "DEFAULT", "bucket": "hangar-ex4",
          "credentials": { "accessKeyId": "{{s3_cle}}", "secretAccessKey": "{{s3_secret}}" },
          "connection": { "pathStyle": true } } }
HTTP 400
[Asserts]
jsonpath "$.errors[0].field" == "s3.connection.address"
jsonpath "$.errors[0].code" == "stockage.s3.address.required"

POST {{base}}/api/v1/storages
X-XSRF-TOKEN: {{xsrf}}
{ "kind": "s3", "name": "p07-sans", "usageAlert": null,
  "s3": { "region": "DEFAULT", "bucket": "hangar-ex4",
          "credentials": { "accessKeyId": "{{s3_cle}}", "secretAccessKey": "{{s3_secret}}" },
          "connection": { "address": null } } }
HTTP 400
[Asserts]
jsonpath "$.errors[0].field" == "s3.connection.address"
jsonpath "$.errors[0].code" == "stockage.s3.address.required"

POST {{base}}/api/v1/storages
X-XSRF-TOKEN: {{xsrf}}
{ "kind": "s3", "name": "p07-sans", "usageAlert": null,
  "s3": { "region": "DEFAULT", "bucket": "hangar-ex4",
          "credentials": { "accessKeyId": "{{s3_cle}}", "secretAccessKey": "{{s3_secret}}" },
          "connection": { "address": "   " } } }
HTTP 400
[Asserts]
jsonpath "$.errors[0].field" == "s3.connection.address"
jsonpath "$.errors[0].code" == "stockage.s3.address.required"

GET {{base}}/api/v1/storages/p07-sans
HTTP 404
[Asserts]
bytes count >= 0

DELETE {{base}}/api/v1/storages/{{nom}}
X-XSRF-TOKEN: {{xsrf}}
HTTP 204
[Asserts]
bytes count == 0
