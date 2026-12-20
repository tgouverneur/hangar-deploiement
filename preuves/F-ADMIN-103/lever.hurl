# F-ADMIN-103 : lever le mode lecture seule ; lever quand rien n'est gelé : refus (409).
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
POST {{base}}/api/v1/read-only/freeze
X-XSRF-TOKEN: {{xsrf}}
{ "reason": "preuve 103" }
HTTP 200
[Asserts]
jsonpath "$.frozen" == true

# Le gel est vu par toutes les instances en 5 s au plus (D-009) : on attend 5 s, puis chaque instance le voit (tourniquet).
GET {{base}}/api/v1/status/writable
[Options]
delay: 5000
HTTP 503
[Asserts]
bytes count >= 0

GET {{base}}/api/v1/status/writable
HTTP 503
[Asserts]
bytes count >= 0

POST {{base}}/api/v1/read-only/release
X-XSRF-TOKEN: {{xsrf}}
HTTP 200
[Asserts]
jsonpath "$.frozen" == false

# La levée est vue par toutes les instances en 5 s au plus (D-009) : on attend 5 s, puis chaque instance la voit (tourniquet).
GET {{base}}/api/v1/status/writable
[Options]
delay: 5000
HTTP 200
[Asserts]
bytes count >= 0

GET {{base}}/api/v1/status/writable
HTTP 200
[Asserts]
bytes count >= 0

POST {{base}}/api/v1/read-only/release
X-XSRF-TOKEN: {{xsrf}}
HTTP 409
[Asserts]
header "Content-Type" contains "application/problem+json"

POST {{base}}/api/v1/log-levels
X-XSRF-TOKEN: {{xsrf}}
{ "name": "com.example.degel", "level": "DEBUG" }
HTTP 200
[Asserts]
jsonpath "$.level" == "DEBUG"

DELETE {{base}}/api/v1/log-levels/com.example.degel
X-XSRF-TOKEN: {{xsrf}}
HTTP 204
[Asserts]
bytes count == 0
