# F-SECURITE-098 : configuration d'accès anonyme enregistrée : relue telle qu'enregistrée.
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

PUT {{base}}/api/v1/security/anonymous
X-XSRF-TOKEN: {{xsrf}}
{
  "enabled": true,
  "userId": "anonymous",
  "realm": "local-authenticating"
}
HTTP 200
[Asserts]
jsonpath "$.enabled" == true

GET {{base}}/api/v1/security/anonymous
HTTP 200
[Asserts]
jsonpath "$.enabled" == true
jsonpath "$.userId" == "anonymous"
