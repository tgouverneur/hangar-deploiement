# F-SECURITE-109 : durée de validité des tickets de reconfirmation : le ticket porte son expiration, courte.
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

POST {{base}}/api/v1/ui/password-confirmations
X-XSRF-TOKEN: {{xsrf}}
{
  "username": "{{utilisateur}}",
  "password": "{{mot_de_passe}}"
}
HTTP 201
[Asserts]
jsonpath "$.ticket" isString
jsonpath "$.expiresAt" isIsoDate
