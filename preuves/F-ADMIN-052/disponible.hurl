# F-ADMIN-052 : le serveur est-il disponible ? 200 sans corps, sans session, même si le client demande du JSON.
GET {{base}}/api/v1/status
Accept: application/json
HTTP 200
[Asserts]
bytes count == 0
