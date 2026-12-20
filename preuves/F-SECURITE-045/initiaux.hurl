# F-SECURITE-045 : configuration initiale des royaumes : le royaume local est actif.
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

GET {{base}}/api/v1/security/realms
HTTP 200
[Asserts]
jsonpath "$.active[0]" == "local-authenticating"
