# F-ADMIN-053 : le serveur accepte-t-il les écritures ? 200 hors gel ; 503 pendant le gel (voir F-ADMIN-102).
GET {{base}}/api/v1/status/writable
Accept: application/json
HTTP 200
[Asserts]
bytes count == 0
