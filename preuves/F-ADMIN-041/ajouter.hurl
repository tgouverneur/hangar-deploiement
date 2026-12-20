# F-ADMIN-041 : ajouter un journaliseur et son niveau ; niveau hors liste refusé (request.malformed). Remis à la fin.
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
{ "name": "com.example.preuve41", "level": "BAVARD" }
HTTP 400
[Asserts]
jsonpath "$.code" == "request.malformed"

POST {{base}}/api/v1/log-levels
X-XSRF-TOKEN: {{xsrf}}
{ "name": "com.example.preuve41", "level": "DEBUG" }
HTTP 200
[Asserts]
jsonpath "$.level" == "DEBUG"

GET {{base}}/api/v1/log-levels?q=preuve41
HTTP 200
[Asserts]
jsonpath "$.items[0].name" == "com.example.preuve41"
jsonpath "$.items[0].level" == "DEBUG"
jsonpath "$.items[0].overridden" == true

DELETE {{base}}/api/v1/log-levels/com.example.preuve41
X-XSRF-TOKEN: {{xsrf}}
HTTP 204
[Asserts]
bytes count == 0
