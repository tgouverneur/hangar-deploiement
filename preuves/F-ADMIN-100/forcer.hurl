# F-ADMIN-100 : levée forcée du mode lecture seule ; même scénario que F-ADMIN-104.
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
{ "reason": "preuve 104" }
HTTP 200
[Asserts]
jsonpath "$.frozen" == true
# Seul un administrateur pose le gel ; aucune tâche ne le demande (Q-ADMIN-008, E-ADMIN-007).
jsonpath "$.frozenManually" == true
jsonpath "$.systemInitiated" == false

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

POST {{base}}/api/v1/read-only/force-release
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

GET {{base}}/api/v1/read-only
HTTP 200
[Asserts]
jsonpath "$.frozen" == false
jsonpath "$.systemInitiated" == false
