# F-SOCLE-054 : liste de choix des sélecteurs de contenu : un sélecteur créé (DEPOTS) y apparaît, id = nom ; supprimé, il
# n'y est plus. (Vague 1 : la liste était vide, DEPOTS n'existait pas encore.)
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

POST {{base}}/api/v1/content-selectors
X-XSRF-TOKEN: {{xsrf}}
{"name": "preuve-sel-{{newUuid}}", "expression": "format == \"raw\""}
HTTP 201
[Captures]
sel: jsonpath "$.name"

GET {{base}}/api/v1/choices/selectors
HTTP 200
[Asserts]
jsonpath "$" isCollection
jsonpath "$[*].id" includes "{{sel}}"
jsonpath "$[*].name" includes "{{sel}}"

DELETE {{base}}/api/v1/content-selectors/{{sel}}
X-XSRF-TOKEN: {{xsrf}}
HTTP 204

GET {{base}}/api/v1/choices/selectors
HTTP 200
[Asserts]
jsonpath "$[*].id" not includes "{{sel}}"
