# F-DEPOTS-128 : type de privilège repository-view : listé avec ses champs ; un privilège de ce type créé, sa permission relue, supprimé.
POST {{base}}/api/v1/session
{"username": "{{utilisateur}}", "password": "{{mot_de_passe}}"}
HTTP 200
[Captures]
xsrf: cookie "XSRF-TOKEN"

GET {{base}}/api/v1/security/privilege-types
HTTP 200
[Asserts]
jsonpath "$.items[*].id" contains "repository-view"

POST {{base}}/api/v1/security/privileges
X-XSRF-TOKEN: {{xsrf}}
{"name": "preuve-{{newUuid}}", "description": "Preuve", "type": "repository-view", "properties": {"format": "raw", "repository": "demo-raw", "actions": ["browse", "read"]}}
HTTP 201
[Captures]
p: jsonpath "$.name"

GET {{base}}/api/v1/security/privileges/{{p}}
HTTP 200
[Asserts]
jsonpath "$.type" == "repository-view"
jsonpath "$.permission" startsWith "repository-view:"
jsonpath "$.permission" endsWith "raw:demo-raw:browse,read"

DELETE {{base}}/api/v1/security/privileges/{{p}}
X-XSRF-TOKEN: {{xsrf}}
HTTP 204
