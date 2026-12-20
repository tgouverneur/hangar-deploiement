# F-SECURITE-092 : utilisateur dans le contexte des journaux (RG-SECURITE-138, RG-SOCLE-065) : la ligne écrite pendant une
# requête de l'administrateur (marqueur du journal, F-ADMIN-039) porte son identifiant entre le nœud et la classe ; une ligne
# d'un traitement interne porte « *SYSTEM ».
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

GET {{base}}/api/v1/logs/instances
HTTP 200
[Captures]
i1: jsonpath "$.items[0].id"
[Asserts]
jsonpath "$.items" count == 2

POST {{base}}/api/v1/logs/instances/{{i1}}/marker
X-XSRF-TOKEN: {{xsrf}}
{ "message": "preuve-utilisateur-092-{{newUuid}}" }
HTTP 204
[Asserts]
bytes count == 0

GET {{base}}/api/v1/logs/instances/{{i1}}/files/content?name=hangar.log&last=102400
[Options]
retry: 5
retry-interval: 500
HTTP 200
[Asserts]
body matches "\\] \\S+ {{utilisateur}} \\S+ - [^\\n]*preuve-utilisateur-092-"
body matches /\] \S+ \*SYSTEM \S+ - /
