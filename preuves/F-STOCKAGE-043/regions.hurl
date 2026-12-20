# F-STOCKAGE-043 : régions S3 proposées (DEFAULT d'abord) et types d'alerte par type de stockage.
POST {{base}}/api/v1/session
{
  "username": "{{utilisateur}}",
  "password": "{{mot_de_passe}}"
}
HTTP 200
[Asserts]
jsonpath "$.authenticated" == true
GET {{base}}/api/v1/storage-kinds
HTTP 200
[Asserts]
jsonpath "$.s3Regions[0]" == "DEFAULT"
jsonpath "$.s3Regions" includes "eu-west-1"
jsonpath "$.kinds[?(@.kind=='s3')].usageAlertKinds[*]" includes "usedSpace"
jsonpath "$.kinds[*].kind" includes "group"
