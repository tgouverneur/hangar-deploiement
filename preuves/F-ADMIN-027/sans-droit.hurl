# F-ADMIN-027, sans droit (vérification ADMIN, rattrapage E, 2026-12-21) : un utilisateur qui ne fait que voir les dépôts
# (repository-view) ne peut ni créer, ni lire, ni couper le webhook global « audit » (403) ; un niveau de journal qu'il essaie
# de poser est refusé (403) et n'envoie rien au webhook (RG-ADMIN-028 : aucun audit sans changement). Sans session : 401
# (anonyme.hurl).
POST {{base}}/api/v1/session
{"username": "{{utilisateur}}", "password": "{{mot_de_passe}}"}
HTTP 200
[Captures]
xsrf: cookie "XSRF-TOKEN"

POST {{base}}/api/v1/capabilities
X-XSRF-TOKEN: {{xsrf}}
{"typeId": "webhook.global", "notes": "Proof F-ADMIN-027 rights", "properties": {"names": ["audit"], "url": "http://recepteur-webhooks:8080/f-admin-027-droit/{{newUuid}}"}}
HTTP 201
[Captures]
c: jsonpath "$.id"
url: jsonpath "$.properties.url"
chemin: jsonpath "$.properties.url" regex "^http://recepteur-webhooks:8080(/f-admin-027-droit/.+)$"

POST {{base}}/api/v1/security/privileges
X-XSRF-TOKEN: {{xsrf}}
{"name": "preuve-wha-vue-{{newUuid}}", "description": "Preuve", "type": "repository-view", "properties": {"format": "*", "repository": "*", "actions": ["*"]}}
HTTP 201
[Captures]
pv: jsonpath "$.name"

POST {{base}}/api/v1/security/roles
X-XSRF-TOKEN: {{xsrf}}
{"id": "preuve-wha-vue-{{newUuid}}", "name": "Preuve webhook audit {{newUuid}}", "description": "Preuve", "source": "local", "privileges": ["{{pv}}"], "roles": []}
HTTP 201
[Captures]
rolev: jsonpath "$.id"

POST {{base}}/api/v1/security/local-users
X-XSRF-TOKEN: {{xsrf}}
{"userId": "preuve-wha-vue-{{newUuid}}", "firstName": "Preuve", "lastName": "Audit", "email": "preuve-wha-vue@example.org", "status": "active", "password": "mot-de-passe-de-preuve", "roles": ["{{rolev}}"]}
HTTP 201
[Captures]
v: jsonpath "$.userId"

POST {{base}}/api/v1/capabilities
Content-Type: application/json
[BasicAuth]
{{v}}: mot-de-passe-de-preuve
{"typeId": "webhook.global", "properties": {"names": ["audit"], "url": "http://recepteur-webhooks:8080/f-admin-027-vue"}}
HTTP 403
[Asserts]
jsonpath "$.code" == "auth.forbidden"

GET {{base}}/api/v1/capabilities/{{c}}
[BasicAuth]
{{v}}: mot-de-passe-de-preuve
HTTP 403
[Asserts]
body not contains "recepteur-webhooks"

PUT {{base}}/api/v1/capabilities/{{c}}
Content-Type: application/json
[BasicAuth]
{{v}}: mot-de-passe-de-preuve
{"enabled": false, "properties": {"names": ["audit"], "url": "{{url}}"}}
HTTP 403

DELETE {{base}}/api/v1/capabilities/{{c}}
[BasicAuth]
{{v}}: mot-de-passe-de-preuve
HTTP 403

GET {{base}}/api/v1/capabilities/{{c}}
HTTP 200
[Asserts]
jsonpath "$.enabled" == true

# Niveau de journal refusé : aucun appel qui le nomme.
POST {{base}}/api/v1/log-levels
Content-Type: application/json
[BasicAuth]
{{v}}: mot-de-passe-de-preuve
{"name": "com.example.preuve.refus.{{newUuid}}", "level": "DEBUG"}
HTTP 403
[Asserts]
jsonpath "$.code" == "auth.forbidden"

GET {{webhooks}}/_appels?chemin={{chemin}}
[Options]
delay: 2000
HTTP 200
[Asserts]
body not contains "com.example.preuve.refus."

DELETE {{base}}/api/v1/capabilities/{{c}}
X-XSRF-TOKEN: {{xsrf}}
HTTP 204

DELETE {{base}}/api/v1/security/users/local/{{v}}
X-XSRF-TOKEN: {{xsrf}}
HTTP 204

DELETE {{base}}/api/v1/security/roles/{{rolev}}
X-XSRF-TOKEN: {{xsrf}}
HTTP 204

DELETE {{base}}/api/v1/security/privileges/{{pv}}
X-XSRF-TOKEN: {{xsrf}}
HTTP 204
