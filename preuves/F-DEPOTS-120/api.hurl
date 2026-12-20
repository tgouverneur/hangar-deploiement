# F-DEPOTS-120 : privilèges de dépôt par l'API : repository-view donne la lecture d'un dépôt (un utilisateur d'essai lit
# demo-raw par /repository/ et ne voit aucun réglage de dépôt).
POST {{base}}/api/v1/session
{"username": "{{utilisateur}}", "password": "{{mot_de_passe}}"}
HTTP 200
[Captures]
xsrf: cookie "XSRF-TOKEN"

POST {{base}}/api/v1/security/privileges
X-XSRF-TOKEN: {{xsrf}}
{"name": "preuve-{{newUuid}}", "description": "Preuve", "type": "repository-view", "properties": {"format": "raw", "repository": "demo-raw", "actions": ["browse", "read"]}}
HTTP 201
[Captures]
p: jsonpath "$.name"

POST {{base}}/api/v1/security/roles
X-XSRF-TOKEN: {{xsrf}}
{"id": "preuve-lecture-{{newUuid}}", "name": "Preuve lecture {{newUuid}}", "description": "Preuve", "source": "local", "privileges": ["{{p}}"], "roles": []}
HTTP 201
[Captures]
role: jsonpath "$.id"

POST {{base}}/api/v1/security/local-users
X-XSRF-TOKEN: {{xsrf}}
{"userId": "preuve-{{newUuid}}", "firstName": "Preuve", "lastName": "Lecture", "email": "preuve-lecture@example.org", "status": "active", "password": "mot-de-passe-de-preuve", "roles": ["{{role}}"]}
HTTP 201
[Captures]
u: jsonpath "$.userId"

GET {{base}}/repository/demo-raw/docs/guide.txt
[BasicAuth]
{{u}}: mot-de-passe-de-preuve
[Options]
retry: 20
retry-interval: 300
HTTP 200

GET {{base}}/api/v1/repository-settings
[BasicAuth]
{{u}}: mot-de-passe-de-preuve
HTTP 200
[Asserts]
jsonpath "$.items" count == 0

DELETE {{base}}/api/v1/security/users/local/{{u}}
X-XSRF-TOKEN: {{xsrf}}
HTTP 204

DELETE {{base}}/api/v1/security/roles/{{role}}
X-XSRF-TOKEN: {{xsrf}}
HTTP 204

DELETE {{base}}/api/v1/security/privileges/{{p}}
X-XSRF-TOKEN: {{xsrf}}
HTTP 204
