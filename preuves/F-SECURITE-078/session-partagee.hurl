# F-SECURITE-078 : session gardée en base, reconnue par toutes les instances (X-002) : huit lectures de suite par le
# répartiteur sans affinité.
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

GET {{base}}/api/v1/security/account
HTTP 200
[Asserts]
jsonpath "$.userId" == "{{utilisateur}}"
GET {{base}}/api/v1/security/account
HTTP 200
[Asserts]
jsonpath "$.userId" == "{{utilisateur}}"
GET {{base}}/api/v1/security/account
HTTP 200
[Asserts]
jsonpath "$.userId" == "{{utilisateur}}"
GET {{base}}/api/v1/security/account
HTTP 200
[Asserts]
jsonpath "$.userId" == "{{utilisateur}}"
GET {{base}}/api/v1/security/account
HTTP 200
[Asserts]
jsonpath "$.userId" == "{{utilisateur}}"
GET {{base}}/api/v1/security/account
HTTP 200
[Asserts]
jsonpath "$.userId" == "{{utilisateur}}"
GET {{base}}/api/v1/security/account
HTTP 200
[Asserts]
jsonpath "$.userId" == "{{utilisateur}}"
GET {{base}}/api/v1/security/account
HTTP 200
[Asserts]
jsonpath "$.userId" == "{{utilisateur}}"
