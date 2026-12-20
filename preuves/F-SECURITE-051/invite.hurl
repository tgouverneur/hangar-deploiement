# F-SECURITE-051 : accès anonyme actif : sans identifiants, les lectures permises au rôle invité passent ; toute
# écriture et toute lecture réservée demandent une connexion (401).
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

DELETE {{base}}/api/v1/session
X-XSRF-TOKEN: {{xsrf}}
HTTP 204
[Asserts]
bytes count == 0

GET {{base}}/api/v1/security/sign-in-options
[Options]
retry: 25
retry-interval: 200
HTTP 200
[Asserts]
jsonpath "$.guestAccess" == true

GET {{base}}/api/v1/ui/state
HTTP 200
[Asserts]
jsonpath "$.values.anonymousUserId" == "anonymous"

GET {{base}}/api/v1/security/users?source=local
HTTP 401
[Asserts]
jsonpath "$.code" == "auth.required"

POST {{base}}/api/v1/security/privileges
{
  "name": "invite-{{newUuid}}",
  "type": "wildcard",
  "properties": {"pattern": "x:read"}
}
HTTP 401
[Asserts]
jsonpath "$.code" == "auth.required"
