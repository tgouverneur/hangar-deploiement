# F-SECURITE-007 : supprimer un utilisateur ; ni soi-même, ni l'invité quand l'accès invité est actif (RG-SECURITE-014,
# 015, comme l'origine : DefaultSecuritySystem.deleteUser).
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

DELETE {{base}}/api/v1/security/users/local/{{utilisateur}}
X-XSRF-TOKEN: {{xsrf}}
HTTP 409
[Asserts]
jsonpath "$.code" == "securite.user.self"

DELETE {{base}}/api/v1/security/users/local/anonymous
X-XSRF-TOKEN: {{xsrf}}
HTTP 409
[Asserts]
jsonpath "$.code" == "securite.user.anonymous"

POST {{base}}/api/v1/security/local-users
X-XSRF-TOKEN: {{xsrf}}
{
  "userId": "p7-{{newUuid}}",
  "firstName": "Essai",
  "lastName": "Preuve",
  "email": "essai@example.org",
  "status": "active",
  "password": "preuve-2026-mot",
  "roles": ["demo-dev"]
}
HTTP 201
[Captures]
uid: jsonpath "$.userId"

DELETE {{base}}/api/v1/security/users/local/{{uid}}
X-XSRF-TOKEN: {{xsrf}}
HTTP 204
[Asserts]
bytes count == 0

GET {{base}}/api/v1/security/users/local/{{uid}}
HTTP 404
[Asserts]
jsonpath "$.status" == 404
