# F-SECURITE-082 : mots de passe hachés : jamais rendus par l'API ; le mot de passe donné à la création ouvre une session.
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

GET {{base}}/api/v1/security/users/local/alice
HTTP 200
[Asserts]
jsonpath "$.password" not exists
body not contains "demo-alice-2026"

GET {{base}}/api/v1/session
[BasicAuth]
alice: demo-alice-2026
HTTP 200
[Asserts]
jsonpath "$.userId" == "alice"
