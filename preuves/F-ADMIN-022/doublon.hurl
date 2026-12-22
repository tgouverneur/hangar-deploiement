# F-ADMIN-022 (RG-ADMIN-020 ; vérification ADMIN, étape 7, 2026-12-22) : dans l'origine, une migration supprimait les capacités
# en double (même type, mêmes propriétés) ; Hangar n'a pas d'anciennes données (Q-TRV-001) et le couple (type, propriétés) est
# unique en base dès la création du schéma : un doublon ne peut pas exister. Une capacité « Global webhook » (plusieurs
# exemplaires permis) est créée, puis la même une seconde fois : refusée (409 admin.capability.duplicate), une seule en liste ;
# avec d'autres propriétés : acceptée. La restauration au démarrage saute aussi un doublon (RestaurationJson, F-ADMIN-092).
POST {{base}}/api/v1/session
{"username": "{{utilisateur}}", "password": "{{mot_de_passe}}"}
HTTP 200
[Captures]
xsrf: cookie "XSRF-TOKEN"

POST {{base}}/api/v1/capabilities
X-XSRF-TOKEN: {{xsrf}}
{"typeId": "webhook.global", "notes": "Proof F-ADMIN-022 {{newUuid}}", "properties": {"names": ["repository"], "url": "http://recepteur-webhooks:8080/f-admin-022/{{newUuid}}"}}
HTTP 201
[Captures]
c1: jsonpath "$.id"
url: jsonpath "$.properties.url"
n: jsonpath "$.notes"

POST {{base}}/api/v1/capabilities
X-XSRF-TOKEN: {{xsrf}}
{"typeId": "webhook.global", "notes": "{{n}}", "properties": {"names": ["repository"], "url": "{{url}}"}}
HTTP 409
[Asserts]
jsonpath "$.code" == "admin.capability.duplicate"

GET {{base}}/api/v1/capabilities?size=100
HTTP 200
[Asserts]
jsonpath "$.items[?(@.notes == '{{n}}')]" count == 1

POST {{base}}/api/v1/capabilities
X-XSRF-TOKEN: {{xsrf}}
{"typeId": "webhook.global", "notes": "{{n}}", "properties": {"names": ["repository", "audit"], "url": "{{url}}"}}
HTTP 201
[Captures]
c2: jsonpath "$.id"

GET {{base}}/api/v1/capabilities?size=100
HTTP 200
[Asserts]
jsonpath "$.items[?(@.notes == '{{n}}')]" count == 2

DELETE {{base}}/api/v1/capabilities/{{c1}}
X-XSRF-TOKEN: {{xsrf}}
HTTP 204

DELETE {{base}}/api/v1/capabilities/{{c2}}
X-XSRF-TOKEN: {{xsrf}}
HTTP 204
