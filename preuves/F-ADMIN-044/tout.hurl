# F-ADMIN-044 : remettre tous les journaliseurs à leur niveau par défaut : plus aucun « modifié ».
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
POST {{base}}/api/v1/log-levels
X-XSRF-TOKEN: {{xsrf}}
{ "name": "com.example.preuve44", "level": "DEBUG" }
HTTP 200
[Asserts]
jsonpath "$.level" == "DEBUG"

DELETE {{base}}/api/v1/log-levels
X-XSRF-TOKEN: {{xsrf}}
HTTP 204
[Asserts]
bytes count == 0

GET {{base}}/api/v1/log-levels?size=100
HTTP 200
[Asserts]
jsonpath "$.items[?(@.overridden==true)]" count == 0
jsonpath "$.items[*].name" not includes "com.example.preuve44"
