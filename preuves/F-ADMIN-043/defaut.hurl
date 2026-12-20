# F-ADMIN-043 : remettre un journaliseur à son niveau par défaut : il n'est plus « modifié ».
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
{ "name": "com.example.preuve43", "level": "TRACE" }
HTTP 200
[Asserts]
jsonpath "$.level" == "TRACE"

DELETE {{base}}/api/v1/log-levels/com.example.preuve43
X-XSRF-TOKEN: {{xsrf}}
HTTP 204
[Asserts]
bytes count == 0

GET {{base}}/api/v1/log-levels?q=preuve43
HTTP 200
[Asserts]
jsonpath "$.items[?(@.overridden==true)]" count == 0
