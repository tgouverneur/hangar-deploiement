# F-SECURITE-043 : écran Realms : disponibles et actifs, contrôles à l'enregistrement (au moins un ; inconnus refusés).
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
[Captures]
actifs: jsonpath "$.active[0]"
[Asserts]
jsonpath "$.available[*].id" includes "local-authenticating"
jsonpath "$.active" includes "local-authenticating"

PUT {{base}}/api/v1/security/realms
X-XSRF-TOKEN: {{xsrf}}
{
  "active": []
}
HTTP 400
[Asserts]
jsonpath "$.errors[0].code" == "securite.realms.active.none"

PUT {{base}}/api/v1/security/realms
X-XSRF-TOKEN: {{xsrf}}
{
  "active": ["local-authenticating", "royaume-inconnu"]
}
HTTP 400
[Asserts]
jsonpath "$.errors[0].code" == "securite.realms.active.unknown"

POST {{base}}/api/v1/session
{
  "username": "alice",
  "password": "demo-alice-2026"
}
HTTP 200
[Asserts]
jsonpath "$.userId" == "alice"

GET {{base}}/api/v1/security/realms
HTTP 403
[Asserts]
jsonpath "$.code" == "auth.forbidden"
