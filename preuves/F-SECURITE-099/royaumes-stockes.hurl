# F-SECURITE-099 : configuration des royaumes enregistrée : relue telle qu'enregistrée.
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

PUT {{base}}/api/v1/security/realms
X-XSRF-TOKEN: {{xsrf}}
{
  "active": ["local-authenticating"]
}
HTTP 200
[Asserts]
jsonpath "$.active[0]" == "local-authenticating"

GET {{base}}/api/v1/security/realms
HTTP 200
[Asserts]
jsonpath "$.active" count == 1
