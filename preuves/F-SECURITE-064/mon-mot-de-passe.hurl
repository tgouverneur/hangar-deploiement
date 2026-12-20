# F-SECURITE-064 : changer son mot de passe : droit userschangepw:create (sans lui : refus), ticket de reconfirmation.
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
  "id": "r64-{{newUuid}}",
  "name": "Change own password",
  "source": "local",
  "privileges": ["hangar-userschangepw"],
  "roles": []
}
HTTP 201
[Captures]
rid: jsonpath "$.id"

POST {{base}}/api/v1/security/local-users
X-XSRF-TOKEN: {{xsrf}}
{
  "userId": "p64-{{newUuid}}",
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

DELETE {{base}}/api/v1/session
X-XSRF-TOKEN: {{xsrf}}
HTTP 204
[Asserts]
bytes count == 0

POST {{base}}/api/v1/session
{
  "username": "{{uid}}",
  "password": "preuve-2026-mot"
}
HTTP 200
[Asserts]
jsonpath "$.userId" == "{{uid}}"

PUT {{base}}/api/v1/security/account/password
X-XSRF-TOKEN: {{xsrf}}
{
  "password": "nouveau-2026-mot",
  "ticket": "faux-ticket"
}
HTTP 403
[Asserts]
jsonpath "$.code" == "securite.confirmation.expired"

POST {{base}}/api/v1/ui/password-confirmations
X-XSRF-TOKEN: {{xsrf}}
{
  "username": "{{uid}}",
  "password": "preuve-2026-mot"
}
HTTP 201
[Captures]
ticket: jsonpath "$.ticket"
[Asserts]
jsonpath "$.ticket" isString

PUT {{base}}/api/v1/security/account/password
X-XSRF-TOKEN: {{xsrf}}
{
  "password": "nouveau-2026-mot",
  "ticket": "{{ticket}}"
}
HTTP 204
[Asserts]
bytes count == 0

GET {{base}}/api/v1/session
[BasicAuth]
{{uid}}: nouveau-2026-mot
HTTP 200
[Asserts]
jsonpath "$.userId" == "{{uid}}"

POST {{base}}/api/v1/session
{
  "username": "{{utilisateur}}",
  "password": "{{mot_de_passe}}"
}
HTTP 200
[Asserts]
jsonpath "$.authenticated" == true

DELETE {{base}}/api/v1/security/users/local/{{uid}}
X-XSRF-TOKEN: {{xsrf}}
HTTP 204
[Asserts]
bytes count == 0

DELETE {{base}}/api/v1/security/roles/{{rid}}
X-XSRF-TOKEN: {{xsrf}}
HTTP 204
[Asserts]
bytes count == 0

GET {{base}}/api/v1/security/account
[BasicAuth]
alice: demo-alice-2026
HTTP 200
[Asserts]
jsonpath "$.userId" == "alice"

PUT {{base}}/api/v1/security/account/password
[BasicAuth]
alice: demo-alice-2026
{
  "password": "nouveau-2026-mot",
  "ticket": "faux-ticket"
}
HTTP 403
[Asserts]
jsonpath "$.code" == "auth.forbidden"
