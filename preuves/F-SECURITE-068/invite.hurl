# F-SECURITE-068 : « Continue as guest » : proposé seulement si l'accès invité est actif ; sans session, l'état des écrans
# porte l'utilisateur invité.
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

GET {{base}}/api/v1/security/sign-in-options
[Options]
retry: 25
retry-interval: 200
HTTP 200
[Asserts]
jsonpath "$.guestAccess" == true
