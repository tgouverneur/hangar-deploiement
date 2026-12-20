# F-SECURITE-094 (durée de vie du cache de sécurité : sans cache, effet immédiat) : un changement de sécurité vaut tout de suite : un rôle retiré à un utilisateur lui retire ses droits
# à la requête suivante (pas de cache à invalider : tout est relu en base).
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
  "userId": "p94-{{newUuid}}",
  "firstName": "Essai",
  "lastName": "Preuve",
  "email": "essai@example.org",
  "status": "active",
  "password": "preuve-2026-mot",
  "roles": ["demo-ops"]
}
HTTP 201
[Captures]
uid: jsonpath "$.userId"
v: jsonpath "$.version"

GET {{base}}/api/v1/security/roles
[BasicAuth]
{{uid}}: preuve-2026-mot
HTTP 200
[Asserts]
jsonpath "$.items" count > 0

PUT {{base}}/api/v1/security/local-users/{{uid}}
X-XSRF-TOKEN: {{xsrf}}
{
  "userId": "{{uid}}",
  "firstName": "Essai",
  "lastName": "Preuve",
  "email": "essai@example.org",
  "status": "active",
  "roles": ["demo-dev"],
  "version": {{v}}
}
HTTP 200
[Asserts]
jsonpath "$.roles" not includes "demo-ops"

GET {{base}}/api/v1/security/roles
[BasicAuth]
{{uid}}: preuve-2026-mot
HTTP 403
[Asserts]
jsonpath "$.code" == "auth.forbidden"

DELETE {{base}}/api/v1/security/users/local/{{uid}}
X-XSRF-TOKEN: {{xsrf}}
HTTP 204
[Asserts]
bytes count == 0
