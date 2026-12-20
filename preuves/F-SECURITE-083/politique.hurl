# F-SECURITE-083 : politique de mot de passe : mot de passe obligatoire à la création (aucune autre règle par défaut).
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
  "userId": "p83-{{newUuid}}",
  "firstName": "Essai",
  "lastName": "Preuve",
  "email": "essai@example.org",
  "status": "active",
  "password": "",
  "roles": ["demo-dev"]
}
HTTP 400
[Asserts]
jsonpath "$.errors[*].field" includes "password"
