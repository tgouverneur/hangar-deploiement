# F-COQUILLE-017 : adresse inconnue : la page de l'application est servie (200, E-SOCLE-013), l'écran dit « Page not
# found » ; une adresse d'API inconnue répond un problème 404.
GET {{base}}/nulle-part/ici
HTTP 200
[Asserts]
xpath "string(//title)" == "Hangar"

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

GET {{base}}/api/v1/nulle-part
HTTP 404
[Asserts]
jsonpath "$.code" == "request.not-found"
