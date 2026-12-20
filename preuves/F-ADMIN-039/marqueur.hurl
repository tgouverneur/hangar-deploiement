# F-ADMIN-039 : insérer un marqueur dans le journal d'une instance (même appelée par l'autre instance) ; F-ADMIN-037 : il
# se lit dans hangar.log de cette instance.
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

POST {{base}}/api/v1/logs/instances/{{i1}}/marker
X-XSRF-TOKEN: {{xsrf}}
{ "message": "preuve-marqueur-039" }
HTTP 204
[Asserts]
bytes count == 0

GET {{base}}/api/v1/logs/instances/{{i1}}/files/content?name=hangar.log&last=102400
[Options]
retry: 5
retry-interval: 500
HTTP 200
[Asserts]
body contains "preuve-marqueur-039"
