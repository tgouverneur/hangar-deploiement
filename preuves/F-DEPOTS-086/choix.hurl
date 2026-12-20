# F-DEPOTS-086 : politiques proposées dans le formulaire d'un dépôt, par format : une politique raw est proposée pour raw,
# pas pour maven2.
POST {{base}}/api/v1/session
{"username": "{{utilisateur}}", "password": "{{mot_de_passe}}"}
HTTP 200
[Captures]
xsrf: cookie "XSRF-TOKEN"

POST {{base}}/api/v1/cleanup-policies
X-XSRF-TOKEN: {{xsrf}}
{"name": "preuve-{{newUuid}}", "format": "raw", "criteria": {"publishedMoreThanDays": 30}}
HTTP 201
[Captures]
p: jsonpath "$.name"

GET {{base}}/api/v1/cleanup-policy-choices?format=raw
HTTP 200
[Asserts]
body contains "{{p}}"

GET {{base}}/api/v1/cleanup-policy-choices?format=maven2
HTTP 200
[Asserts]
body not contains "{{p}}"

DELETE {{base}}/api/v1/cleanup-policies/{{p}}
X-XSRF-TOKEN: {{xsrf}}
HTTP 204
