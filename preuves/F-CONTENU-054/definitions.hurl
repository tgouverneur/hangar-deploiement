# F-CONTENU-054 : définitions d'envoi par format : maven2 (champs de coordonnées, plusieurs fichiers), raw, apt.
POST {{base}}/api/v1/session
{"username": "{{utilisateur}}", "password": "{{mot_de_passe}}"}
HTTP 200
[Captures]
xsrf: cookie "XSRF-TOKEN"

GET {{base}}/api/v1/upload/definitions
HTTP 200
[Asserts]
jsonpath "$.items[*].format" contains "maven2"
jsonpath "$.items[*].format" contains "raw"
jsonpath "$.items[*].format" contains "apt"

GET {{base}}/api/v1/upload/definitions/maven2
HTTP 200
[Asserts]
jsonpath "$.componentFields[*].name" contains "groupId"
jsonpath "$.multipleFiles" == true

GET {{base}}/api/v1/upload/definitions/npm
HTTP 404
