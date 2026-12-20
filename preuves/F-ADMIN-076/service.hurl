# F-ADMIN-076 : paramètres et état du service de téléchargement.
GET {{base}}/api/v1/download-service/settings
HTTP 200
[Asserts]
jsonpath "$.keepAlive" isBoolean

GET {{base}}/api/v1/download-service/status
HTTP 200
[Asserts]
jsonpath "$.version" exists
