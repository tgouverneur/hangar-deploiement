# F-TRAITEMENTS-042 : réponses de l'API non mises en cache (RG-TRAITEMENTS-071, cas T53) : réponse réussie, lecture d'une
# liste, refus 401 et 404 : Cache-Control, Expires et Pragma posés sur toutes les réponses de /api/.
GET {{base}}/api/v1/session
HTTP 200
[Asserts]
header "Cache-Control" == "no-store, no-cache, must-revalidate, proxy-revalidate, max-age=0, s-maxage=0"
header "Expires" == "0"
header "Pragma" == "no-cache"

GET {{base}}/api/v1/tasks
HTTP 401
[Asserts]
header "Cache-Control" == "no-store, no-cache, must-revalidate, proxy-revalidate, max-age=0, s-maxage=0"
header "Expires" == "0"
header "Pragma" == "no-cache"

POST {{base}}/api/v1/session
{
  "username": "{{utilisateur}}",
  "password": "{{mot_de_passe}}"
}
HTTP 200
[Asserts]
header "Cache-Control" contains "no-store"
header "Pragma" == "no-cache"

GET {{base}}/api/v1/tasks
HTTP 200
[Asserts]
header "Cache-Control" == "no-store, no-cache, must-revalidate, proxy-revalidate, max-age=0, s-maxage=0"
header "Expires" == "0"
header "Pragma" == "no-cache"
jsonpath "$.items" exists

GET {{base}}/api/v1/tasks/00000000-0000-4000-8000-000000000000
HTTP 404
[Asserts]
header "Cache-Control" == "no-store, no-cache, must-revalidate, proxy-revalidate, max-age=0, s-maxage=0"
header "Expires" == "0"
header "Pragma" == "no-cache"
