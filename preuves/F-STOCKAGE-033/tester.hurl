# F-STOCKAGE-033 : tester la connexion à un stockage avant de l'enregistrer : File valide → 204 ; S3 injoignable → 400.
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
POST {{base}}/api/v1/storage-connection-tests
X-XSRF-TOKEN: {{xsrf}}
{ "kind": "file", "name": "essai-connexion", "usageAlert": null, "file": { "path": "essai-connexion" } }
HTTP 204
[Asserts]
bytes count == 0

POST {{base}}/api/v1/storage-connection-tests
X-XSRF-TOKEN: {{xsrf}}
{ "kind": "s3", "name": "essai-s3", "usageAlert": null, "s3": { "region": "DEFAULT", "bucket": "absent", "credentials": { "accessKeyId": "x", "secretAccessKey": "y" }, "connection": { "address": "http://absent.invalid:9000", "pathStyle": true } } }
HTTP 400
[Asserts]
header "Content-Type" contains "application/problem+json"
