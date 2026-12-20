# F-ADMIN-101 : lire l'état du mode lecture seule, même sans session.
GET {{base}}/api/v1/read-only
HTTP 200
[Asserts]
jsonpath "$.frozen" == false
jsonpath "$.since" == null
