# F-SECURITE-004 : créer un utilisateur local ; contrôles (rôle inconnu, identifiant pris), puis relu et supprimé.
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
  "userId": "p4-{{newUuid}}",
  "firstName": "Essai",
  "lastName": "Preuve",
  "email": "essai@example.org",
  "status": "active",
  "password": "preuve-preuve",
  "roles": ["role-inconnu"]
}
HTTP 400
[Asserts]
jsonpath "$.errors[0].field" == "roles"
jsonpath "$.errors[0].code" == "securite.user.roles.unknown"

POST {{base}}/api/v1/security/local-users
X-XSRF-TOKEN: {{xsrf}}
{
  "userId": "{{utilisateur}}",
  "firstName": "Essai",
  "lastName": "Preuve",
  "email": "essai@example.org",
  "status": "active",
  "password": "preuve-preuve",
  "roles": ["demo-dev"]
}
HTTP 409
[Asserts]
jsonpath "$.code" == "securite.user.id-taken"

POST {{base}}/api/v1/security/local-users
X-XSRF-TOKEN: {{xsrf}}
{
  "userId": "p4-{{newUuid}}",
  "firstName": "Essai",
  "lastName": "Preuve",
  "email": "essai@example.org",
  "status": "active",
  "password": "preuve-preuve",
  "roles": ["demo-dev"]
}
HTTP 201
[Captures]
uid: jsonpath "$.userId"
[Asserts]
jsonpath "$.roles" includes "demo-dev"
jsonpath "$.status" == "active"

GET {{base}}/api/v1/security/users/local/{{uid}}
HTTP 200
[Asserts]
jsonpath "$.email" == "essai@example.org"

DELETE {{base}}/api/v1/security/users/local/{{uid}}
X-XSRF-TOKEN: {{xsrf}}
HTTP 204
[Asserts]
bytes count == 0
