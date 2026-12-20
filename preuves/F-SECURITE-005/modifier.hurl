# F-SECURITE-005 : modifier un utilisateur local (version gardée : une version périmée est refusée).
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

POST {{base}}/api/v1/security/local-users
X-XSRF-TOKEN: {{xsrf}}
{
  "userId": "p5-{{newUuid}}",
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
v: jsonpath "$.version"

PUT {{base}}/api/v1/security/local-users/{{uid}}
X-XSRF-TOKEN: {{xsrf}}
{
  "userId": "{{uid}}",
  "firstName": "Changé",
  "lastName": "Preuve",
  "email": "change@example.org",
  "status": "disabled",
  "roles": ["demo-ops"],
  "version": {{v}}
}
HTTP 200
[Asserts]
jsonpath "$.firstName" == "Changé"
jsonpath "$.status" == "disabled"
jsonpath "$.roles" includes "demo-ops"

PUT {{base}}/api/v1/security/local-users/{{uid}}
X-XSRF-TOKEN: {{xsrf}}
{
  "userId": "{{uid}}",
  "firstName": "Encore",
  "lastName": "Preuve",
  "email": "change@example.org",
  "status": "active",
  "roles": ["demo-ops"],
  "version": {{v}}
}
HTTP 409
[Asserts]
jsonpath "$.status" == 409

DELETE {{base}}/api/v1/security/users/local/{{uid}}
X-XSRF-TOKEN: {{xsrf}}
HTTP 204
[Asserts]
bytes count == 0
