# F-COQUILLE-005 : se déconnecter (DELETE /api/v1/session, commun.yaml), avec le jeton anti-CSRF (D-020).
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

# Sans l'en-tête X-XSRF-TOKEN : refusé, la session reste ouverte.
DELETE {{base}}/api/v1/session
HTTP 403
[Asserts]
jsonpath "$.code" == "auth.csrf"

GET {{base}}/api/v1/session
HTTP 200
[Asserts]
jsonpath "$.authenticated" == true

DELETE {{base}}/api/v1/session
X-XSRF-TOKEN: {{xsrf}}
HTTP 204
[Asserts]
bytes count == 0

GET {{base}}/api/v1/session
HTTP 200
[Asserts]
jsonpath "$.authenticated" == false
