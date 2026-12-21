# F-SECURITE-076 (RG-SECURITE-079, RG-SECURITE-128) : le royaume de jeton npm (npm-token, en usage dans la démonstration)
# accepte la clé d'un utilisateur qui peut se connecter ; l'utilisateur supprimé, sa clé ne vaut plus rien (401).
POST {{base}}/api/v1/session
{"username": "{{utilisateur}}", "password": "{{mot_de_passe}}"}
HTTP 200
[Captures]
xsrf: cookie "XSRF-TOKEN"

POST {{base}}/api/v1/security/local-users
X-XSRF-TOKEN: {{xsrf}}
{
  "userId": "p76-{{newUuid}}",
  "firstName": "Essai",
  "lastName": "Preuve",
  "email": "essai@example.org",
  "status": "active",
  "password": "preuve-preuve",
  "roles": ["hangar-anonymous"]
}
HTTP 201
[Captures]
uid: jsonpath "$.userId"

PUT {{base}}/repository/npm-hosted-ex/-/user/org.couchdb.user:{{uid}}
{"_id": "org.couchdb.user:{{uid}}", "name": "{{uid}}", "password": "preuve-preuve", "type": "user", "roles": []}
HTTP 201
[Captures]
cle: jsonpath "$.token"

GET {{base}}/repository/npm-hosted-ex/-/whoami
Authorization: Bearer {{cle}}
HTTP 200
[Asserts]
jsonpath "$.username" == "{{uid}}"

DELETE {{base}}/api/v1/security/users/local/{{uid}}
X-XSRF-TOKEN: {{xsrf}}
HTTP 204

GET {{base}}/repository/npm-hosted-ex/-/whoami
Authorization: Bearer {{cle}}
HTTP 401
