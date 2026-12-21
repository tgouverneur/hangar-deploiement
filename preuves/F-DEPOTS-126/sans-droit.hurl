# F-DEPOTS-126, sans droit (vérification DEPOTS, rattrapage E, 2026-12-21) : un utilisateur qui ne fait que voir les dépôts
# (repository-view) ne peut ni créer, ni lire, ni couper le webhook global « repository » (403, capacités) ; sans session : 401 (anonyme.hurl).
# Un dépôt dont la création lui est refusée (403) n'envoie aucun appel au webhook (RG-DEPOTS-120 : un envoi par changement,
# aucun sans changement).
POST {{base}}/api/v1/session
{"username": "{{utilisateur}}", "password": "{{mot_de_passe}}"}
HTTP 200
[Captures]
xsrf: cookie "XSRF-TOKEN"

POST {{base}}/api/v1/capabilities
X-XSRF-TOKEN: {{xsrf}}
{"typeId": "webhook.global", "notes": "Proof F-DEPOTS-126 rights", "properties": {"names": ["repository"], "url": "http://recepteur-webhooks:8080/f-depots-126-droit/{{newUuid}}"}}
HTTP 201
[Captures]
c: jsonpath "$.id"
url: jsonpath "$.properties.url"
chemin: jsonpath "$.properties.url" regex "^http://recepteur-webhooks:8080(/f-depots-126-droit/.+)$"

POST {{base}}/api/v1/security/privileges
X-XSRF-TOKEN: {{xsrf}}
{"name": "preuve-wh-vue-{{newUuid}}", "description": "Preuve", "type": "repository-view", "properties": {"format": "*", "repository": "*", "actions": ["*"]}}
HTTP 201
[Captures]
pv: jsonpath "$.name"

POST {{base}}/api/v1/security/roles
X-XSRF-TOKEN: {{xsrf}}
{"id": "preuve-wh-vue-{{newUuid}}", "name": "Preuve webhook vue {{newUuid}}", "description": "Preuve", "source": "local", "privileges": ["{{pv}}"], "roles": []}
HTTP 201
[Captures]
rolev: jsonpath "$.id"

POST {{base}}/api/v1/security/local-users
X-XSRF-TOKEN: {{xsrf}}
{"userId": "preuve-wh-vue-{{newUuid}}", "firstName": "Preuve", "lastName": "Webhook", "email": "preuve-wh-vue@example.org", "status": "active", "password": "mot-de-passe-de-preuve", "roles": ["{{rolev}}"]}
HTTP 201
[Captures]
v: jsonpath "$.userId"

# Lecture seule des dépôts : ni création, ni lecture, ni modification du webhook.
POST {{base}}/api/v1/capabilities
Content-Type: application/json
[BasicAuth]
{{v}}: mot-de-passe-de-preuve
{"typeId": "webhook.global", "properties": {"names": ["repository"], "url": "http://recepteur-webhooks:8080/f-depots-126-vue"}}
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
{"enabled": false, "properties": {"names": ["repository"], "url": "{{url}}"}}
HTTP 403

DELETE {{base}}/api/v1/capabilities/{{c}}
[BasicAuth]
{{v}}: mot-de-passe-de-preuve
HTTP 403

GET {{base}}/api/v1/capabilities/{{c}}
HTTP 200
[Asserts]
jsonpath "$.enabled" == true

# Création de dépôt refusée : aucun appel qui la nomme (d'autres preuves peuvent créer des dépôts en même temps).
POST {{base}}/api/v1/repositories
Content-Type: application/json
[BasicAuth]
{{v}}: mot-de-passe-de-preuve
{"name": "preuve-wh-refus-{{newUuid}}", "format": "raw", "kind": "hosted", "online": true, "storage": {"name": "default", "checkContentType": false}, "hosted": {"uploadPolicy": "ALLOW"}, "raw": {"contentDisposition": "INLINE"}}
HTTP 403
[Captures]
refus: jsonpath "$.code"

GET {{webhooks}}/_appels?chemin={{chemin}}
[Options]
delay: 2000
HTTP 200
[Asserts]
body not contains "preuve-wh-refus-"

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
