# F-SECURITE-063 : My Account : lire et modifier son profil (courriel contrôlé).
POST {{base}}/api/v1/session
{
  "username": "alice",
  "password": "demo-alice-2026"
}
HTTP 200
[Captures]
xsrf: cookie "XSRF-TOKEN"
[Asserts]
jsonpath "$.userId" == "alice"

GET {{base}}/api/v1/security/account
HTTP 200
[Captures]
prenom: jsonpath "$.firstName"
[Asserts]
jsonpath "$.userId" == "alice"
jsonpath "$.passwordChangeable" == true

PUT {{base}}/api/v1/security/account
X-XSRF-TOKEN: {{xsrf}}
{
  "firstName": "Alice",
  "lastName": "Martin",
  "email": "pas-un-courriel"
}
HTTP 400
[Asserts]
jsonpath "$.errors[0].code" == "value.email.invalid"

PUT {{base}}/api/v1/security/account
X-XSRF-TOKEN: {{xsrf}}
{
  "firstName": "Alice",
  "lastName": "Martin",
  "email": "alice@example.org"
}
HTTP 200
[Asserts]
jsonpath "$.email" == "alice@example.org"
