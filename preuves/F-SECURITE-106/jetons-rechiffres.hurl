# F-SECURITE-106, F-SECURITE-071 (RG-SECURITE-130, 131) : la tâche masquée qui rechiffre les codes de passe des jetons
# utilisateur avec la clé active (les clés d'API ne sont gardées que par leur empreinte). Un utilisateur obtient son jeton ;
# le jeton s'authentifie ; rechiffrement demandé (202), puis redemandé jusqu'à 202 (la première tâche finie) : le même jeton
# s'authentifie toujours, ses codes relus sont les mêmes. Utilisateur et rôle supprimés à la fin.
# Jeton anti-CSRF : le cookie XSRF-TOKEN n'est posé qu'une fois par visiteur (pas à chaque connexion) : lu au début.
GET {{base}}/api/v1/session
HTTP 200
[Captures]
xsrf: cookie "XSRF-TOKEN"

POST {{base}}/api/v1/session
{"username": "{{utilisateur}}", "password": "{{mot_de_passe}}"}
HTTP 200
[Asserts]
jsonpath "$.administrator" == true

GET {{base}}/api/v1/security/user-tokens/settings
HTTP 200
[Asserts]
jsonpath "$.enabled" == true

GET {{base}}/api/v1/security/realms
HTTP 200
[Asserts]
jsonpath "$.active" includes "user-token"

POST {{base}}/api/v1/security/roles
X-XSRF-TOKEN: {{xsrf}}
{"id": "preuve-106-{{newUuid}}", "name": "Preuve 106 {{newUuid}}", "description": "Preuve", "source": "local", "privileges": ["hangar-usertoken-current-read"], "roles": ["demo-dev"]}
HTTP 201
[Captures]
role: jsonpath "$.id"

POST {{base}}/api/v1/security/local-users
X-XSRF-TOKEN: {{xsrf}}
{
  "userId": "j106-{{newUuid}}",
  "firstName": "Essai",
  "lastName": "Jeton",
  "email": "jeton@example.org",
  "status": "active",
  "password": "preuve-preuve",
  "roles": ["{{role}}"]
}
HTTP 201
[Captures]
uid: jsonpath "$.userId"

POST {{base}}/api/v1/session
[Options]
delay: 5500
{
  "username": "{{uid}}",
  "password": "preuve-preuve"
}
HTTP 200

POST {{base}}/api/v1/ui/password-confirmations
X-XSRF-TOKEN: {{xsrf}}
{
  "username": "{{uid}}",
  "password": "preuve-preuve"
}
HTTP 201
[Captures]
t1: jsonpath "$.ticket"
[Asserts]
jsonpath "$.ticket" isString

POST {{base}}/api/v1/security/account/token/reveal
X-XSRF-TOKEN: {{xsrf}}
{ "ticket": "{{t1}}" }
HTTP 201
[Captures]
nom: jsonpath "$.nameCode"
passe: jsonpath "$.passCode"
[Asserts]
jsonpath "$.passCode" isString

GET {{base}}/api/v1/session
[BasicAuth]
{{nom}}: {{passe}}
HTTP 200
[Asserts]
jsonpath "$.userId" == "{{uid}}"

POST {{base}}/api/v1/session
{"username": "{{utilisateur}}", "password": "{{mot_de_passe}}"}
HTTP 200

POST {{base}}/api/v1/security/api-keys/re-encryption
X-XSRF-TOKEN: {{xsrf}}
[Options]
retry: 120
retry-interval: 1000
{}
HTTP 202
[Captures]
tache: jsonpath "$.taskId"
[Asserts]
jsonpath "$.taskId" matches "^[0-9a-f-]{36}$"

GET {{base}}/api/v1/tasks?size=100
HTTP 200
[Asserts]
body not contains "{{tache}}"

POST {{base}}/api/v1/security/api-keys/re-encryption
X-XSRF-TOKEN: {{xsrf}}
[Options]
retry: 120
retry-interval: 1000
{}
HTTP 202
[Asserts]
jsonpath "$.taskId" != "{{tache}}"

GET {{base}}/api/v1/session
[BasicAuth]
{{nom}}: {{passe}}
HTTP 200
[Asserts]
jsonpath "$.userId" == "{{uid}}"

GET {{base}}/api/v1/session
[BasicAuth]
{{nom}}: {{passe}}
HTTP 200
[Asserts]
jsonpath "$.userId" == "{{uid}}"

DELETE {{base}}/api/v1/security/users/local/{{uid}}
X-XSRF-TOKEN: {{xsrf}}
HTTP 204

DELETE {{base}}/api/v1/security/roles/{{role}}
X-XSRF-TOKEN: {{xsrf}}
HTTP 204
