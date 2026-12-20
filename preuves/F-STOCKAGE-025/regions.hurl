# F-STOCKAGE-025 : capacité « Custom S3 regions » : la liste des régions S3 proposées est remplacée, puis rétablie.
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
POST {{base}}/api/v1/capabilities
X-XSRF-TOKEN: {{xsrf}}
{ "typeId": "customs3regions", "properties": { "regions": "eu-hangar-1,eu-hangar-2" } }
HTTP 201
[Captures]
id: jsonpath "$.id"

GET {{base}}/api/v1/storage-kinds
[Options]
retry: 10
retry-interval: 500
HTTP 200
[Asserts]
jsonpath "$.s3Regions" includes "eu-hangar-1"
jsonpath "$.s3Regions" not includes "eu-west-1"

DELETE {{base}}/api/v1/capabilities/{{id}}
X-XSRF-TOKEN: {{xsrf}}
HTTP 204
[Asserts]
bytes count == 0

GET {{base}}/api/v1/storage-kinds
[Options]
retry: 10
retry-interval: 500
HTTP 200
[Asserts]
jsonpath "$.s3Regions" includes "eu-west-1"
