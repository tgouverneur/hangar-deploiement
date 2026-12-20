# F-STOCKAGE-063 : indicateur « calcul des mesures de stockage en cours ».
POST {{base}}/api/v1/session
{
  "username": "{{utilisateur}}",
  "password": "{{mot_de_passe}}"
}
HTTP 200
[Asserts]
jsonpath "$.authenticated" == true
GET {{base}}/api/v1/storage-metrics-status
HTTP 200
[Asserts]
jsonpath "$.computing" isBoolean
