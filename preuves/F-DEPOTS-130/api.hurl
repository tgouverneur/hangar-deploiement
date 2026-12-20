# F-DEPOTS-130 : type de privilège repository-content-selector : listé avec ses champs ; un privilège de ce type créé, sa permission relue, supprimé.
POST {{base}}/api/v1/session
{"username": "{{utilisateur}}", "password": "{{mot_de_passe}}"}
HTTP 200
[Captures]
xsrf: cookie "XSRF-TOKEN"

GET {{base}}/api/v1/security/privilege-types
HTTP 200
[Asserts]
jsonpath "$.items[*].id" contains "repository-content-selector"

POST {{base}}/api/v1/security/privileges
X-XSRF-TOKEN: {{xsrf}}
{"name": "preuve-{{newUuid}}", "description": "Preuve", "type": "repository-content-selector", "properties": {"contentSelector": "docs-raw", "format": "raw", "repository": "demo-raw", "actions": ["read"]}}
HTTP 201
[Captures]
p: jsonpath "$.name"

GET {{base}}/api/v1/security/privileges/{{p}}
HTTP 200
[Asserts]
jsonpath "$.type" == "repository-content-selector"
jsonpath "$.permission" startsWith "repository-content-selector:"
jsonpath "$.permission" endsWith "raw:demo-raw:read"

DELETE {{base}}/api/v1/security/privileges/{{p}}
X-XSRF-TOKEN: {{xsrf}}
HTTP 204
