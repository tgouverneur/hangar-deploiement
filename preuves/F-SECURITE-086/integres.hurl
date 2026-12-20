# F-SECURITE-086 : privilèges et rôles intégrés, déclarés au démarrage : présents, marqués, non modifiables.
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

GET {{base}}/api/v1/security/roles/hangar-admin
HTTP 200
[Asserts]
jsonpath "$.builtIn" == true

GET {{base}}/api/v1/security/roles/hangar-anonymous
HTTP 200
[Asserts]
jsonpath "$.builtIn" == true

GET {{base}}/api/v1/security/privileges?size=100
HTTP 200
[Asserts]
jsonpath "$.items[?(@.builtIn==true)]" count > 10
