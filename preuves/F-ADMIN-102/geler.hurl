# F-ADMIN-102 : activer le mode lecture seule : état « gelé » avec sa raison ; écritures refusées (503 server.read-only),
# /status/writable en 503, lectures permises (jamais 502 : répartiteur corrigé à la vérification de la vague 2) ; F-ADMIN-103 : levé ensuite, les écritures reprennent.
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
{ "reason": "preuve 102" }
HTTP 200
[Asserts]
jsonpath "$.frozen" == true
jsonpath "$.frozenManually" == true

GET {{base}}/api/v1/read-only
HTTP 200
[Asserts]
jsonpath "$.frozen" == true
jsonpath "$.summaryReason" contains "set by an administrator"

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

# Un 503 du serveur n'est pas une panne pour le répartiteur : la lecture suivante répond (et non 502).
GET {{base}}/api/v1/read-only
HTTP 200
[Asserts]
jsonpath "$.frozen" == true

POST {{base}}/api/v1/capabilities
X-XSRF-TOKEN: {{xsrf}}
{ "typeId": "baseurl", "properties": { "url": "https://hangar.example.org" } }
HTTP 503
[Asserts]
jsonpath "$.code" == "server.read-only"

POST {{base}}/api/v1/log-levels
X-XSRF-TOKEN: {{xsrf}}
{ "name": "com.example.gel", "level": "DEBUG" }
HTTP 503
[Asserts]
jsonpath "$.code" == "server.read-only"

GET {{base}}/api/v1/capabilities
HTTP 200
[Asserts]
jsonpath "$.items" exists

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

GET {{base}}/api/v1/status/writable
HTTP 200
[Asserts]
bytes count == 0
