# F-ADMIN-061 : métriques en JSON, et en pièce jointe (download=true).
POST {{base}}/api/v1/session
{
  "username": "{{utilisateur}}",
  "password": "{{mot_de_passe}}"
}
HTTP 200
[Asserts]
jsonpath "$.authenticated" == true
GET {{base}}/api/v1/metrics/data
HTTP 200
[Asserts]
jsonpath "$.gauges" exists
body not contains "nexus"

GET {{base}}/api/v1/metrics/data?download=true
HTTP 200
[Asserts]
header "Content-Disposition" contains "attachment"
