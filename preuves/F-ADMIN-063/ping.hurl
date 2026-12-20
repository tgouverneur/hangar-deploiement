# F-ADMIN-063 : ping des métriques : « pong », réservé aux détenteurs du droit.
GET {{base}}/api/v1/metrics/ping
HTTP 401
[Asserts]
header "Content-Type" contains "application/problem+json"

POST {{base}}/api/v1/session
{
  "username": "{{utilisateur}}",
  "password": "{{mot_de_passe}}"
}
HTTP 200
[Asserts]
jsonpath "$.authenticated" == true
GET {{base}}/api/v1/metrics/ping
HTTP 200
[Asserts]
body contains "pong"
