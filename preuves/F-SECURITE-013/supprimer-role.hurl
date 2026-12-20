# F-SECURITE-013 : supprimer un rôle : il disparaît de l'utilisateur qui l'avait (retiré partout).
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
POST {{base}}/api/v1/security/roles
X-XSRF-TOKEN: {{xsrf}}
{
  "id": "r-{{newUuid}}",
  "name": "Role de preuve",
  "description": "preuve",
  "source": "local",
  "privileges": ["demo-deploy"],
  "roles": []
}
HTTP 201
[Captures]
rid: jsonpath "$.id"
v: jsonpath "$.version"
[Asserts]
jsonpath "$.builtIn" == false

POST {{base}}/api/v1/security/local-users
X-XSRF-TOKEN: {{xsrf}}
{
  "userId": "p13-{{newUuid}}",
  "firstName": "Essai",
  "lastName": "Preuve",
  "email": "essai@example.org",
  "status": "active",
  "password": "preuve-2026-mot",
  "roles": ["demo-dev", "{{rid}}"]
}
HTTP 201
[Captures]
uid: jsonpath "$.userId"

DELETE {{base}}/api/v1/security/roles/{{rid}}
X-XSRF-TOKEN: {{xsrf}}
HTTP 204
[Asserts]
bytes count == 0

GET {{base}}/api/v1/security/roles/{{rid}}
HTTP 404
[Asserts]
jsonpath "$.status" == 404

GET {{base}}/api/v1/security/users/local/{{uid}}
HTTP 200
[Asserts]
jsonpath "$.roles" not includes "{{rid}}"

DELETE {{base}}/api/v1/security/users/local/{{uid}}
X-XSRF-TOKEN: {{xsrf}}
HTTP 204
[Asserts]
bytes count == 0
