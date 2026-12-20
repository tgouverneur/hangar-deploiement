# F-SECURITE-110 : comptes initiaux : l'administrateur (rôle hangar-admin) et l'invité (anonymous).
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

GET {{base}}/api/v1/security/users/local/{{utilisateur}}
HTTP 200
[Asserts]
jsonpath "$.roles" includes "hangar-admin"

GET {{base}}/api/v1/security/users/local/anonymous
HTTP 200
[Asserts]
jsonpath "$.roles" includes "hangar-anonymous"
jsonpath "$.deletable" == false
