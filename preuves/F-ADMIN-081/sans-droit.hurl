# F-ADMIN-081, sans droit (vérification ADMIN, rattrapage E, 2026-12-21) : un support ZIP avec les journaux des jours précédents
# est refusé à un utilisateur qui ne fait que voir les dépôts (403, atlas:create) et sans session (401) ; aucune archive n'est rendue.
POST {{base}}/api/v1/session
{"username": "{{utilisateur}}", "password": "{{mot_de_passe}}"}
HTTP 200
[Captures]
xsrf: cookie "XSRF-TOKEN"

POST {{base}}/api/v1/security/privileges
X-XSRF-TOKEN: {{xsrf}}
{"name": "preuve-zip-vue-{{newUuid}}", "description": "Preuve", "type": "repository-view", "properties": {"format": "*", "repository": "*", "actions": ["*"]}}
HTTP 201
[Captures]
pv: jsonpath "$.name"

POST {{base}}/api/v1/security/roles
X-XSRF-TOKEN: {{xsrf}}
{"id": "preuve-zip-vue-{{newUuid}}", "name": "Preuve support ZIP {{newUuid}}", "description": "Preuve", "source": "local", "privileges": ["{{pv}}"], "roles": []}
HTTP 201
[Captures]
rolev: jsonpath "$.id"

POST {{base}}/api/v1/security/local-users
X-XSRF-TOKEN: {{xsrf}}
{"userId": "preuve-zip-vue-{{newUuid}}", "firstName": "Preuve", "lastName": "Zip", "email": "preuve-zip-vue@example.org", "status": "active", "password": "mot-de-passe-de-preuve", "roles": ["{{rolev}}"]}
HTTP 201
[Captures]
v: jsonpath "$.userId"

POST {{base}}/api/v1/support-zips/now
Content-Type: application/json
[BasicAuth]
{{v}}: mot-de-passe-de-preuve
{"systemInformation": false, "threadDump": false, "configuration": false, "security": false, "logs": false, "taskLogs": false, "replicationLogs": false, "auditLogs": false, "metrics": false, "jmx": false, "archivedLogsDays": 1}
HTTP 403
[Asserts]
header "Content-Type" not contains "zip"
jsonpath "$.code" == "auth.forbidden"

POST {{base}}/api/v1/support-zips
Content-Type: application/json
[BasicAuth]
{{v}}: mot-de-passe-de-preuve
{"archivedLogsDays": 1}
HTTP 403

DELETE {{base}}/api/v1/security/users/local/{{v}}
X-XSRF-TOKEN: {{xsrf}}
HTTP 204

DELETE {{base}}/api/v1/security/roles/{{rolev}}
X-XSRF-TOKEN: {{xsrf}}
HTTP 204

DELETE {{base}}/api/v1/security/privileges/{{pv}}
X-XSRF-TOKEN: {{xsrf}}
HTTP 204
