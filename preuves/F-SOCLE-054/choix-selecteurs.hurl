# F-SOCLE-054 : liste de choix des sélecteurs de contenu (vide tant que DEPOTS n'en crée pas).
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

GET {{base}}/api/v1/choices/selectors
HTTP 200
[Asserts]
jsonpath "$" count == 0
