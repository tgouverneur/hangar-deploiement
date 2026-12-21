# F-SOCLE-038 : version et révision de l'application, lues par About et l'en-tête Server de l'API.
# Connecté : depuis Q-COQUILLE-008 (RG-SOCLE-081, R56), un visiteur non connecté ne reçoit pas l'en-tête Server quand
# l'accès anonyme est désactivé ; la preuve ne dépend donc pas de l'état de l'accès anonyme de la pile.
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

GET {{base}}/api/v1/ui/about
HTTP 200
[Captures]
v: jsonpath "$.version"
[Asserts]
jsonpath "$.revision" matches /^[0-9a-f]{7,}$/

GET {{base}}/api/v1/session
HTTP 200
[Asserts]
header "Server" == "Hangar/{{v}}"

DELETE {{base}}/api/v1/session
X-XSRF-TOKEN: {{xsrf}}
HTTP 204
