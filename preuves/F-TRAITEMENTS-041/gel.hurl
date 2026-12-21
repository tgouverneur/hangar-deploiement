# F-TRAITEMENTS-041 : refus du gel (RG-TRAITEMENTS-069) : 503 server.read-only, problème RFC 9457 avec le texte du
# contrat et un identifiant de suivi (errorId, répété dans X-Hangar-Error-Id), différent à chaque refus ; le gel est levé
# à la fin. Fichier à part de erreurs.hurl : la session de l'administrateur n'y gêne pas les demandes anonymes.
POST {{base}}/api/v1/session
{"username": "{{utilisateur}}", "password": "{{mot_de_passe}}"}
HTTP 200
[Captures]
xsrf: cookie "XSRF-TOKEN"
[Asserts]
jsonpath "$.authenticated" == true

POST {{base}}/api/v1/read-only/freeze
X-XSRF-TOKEN: {{xsrf}}
{"reason": "preuve F-TRAITEMENTS-041"}
HTTP 200
[Asserts]
jsonpath "$.frozen" == true

# Le gel est vu par toutes les instances en 5 s au plus (D-009) : deux demandes, une par instance (tourniquet).
POST {{base}}/api/v1/tasks
X-XSRF-TOKEN: {{xsrf}}
[Options]
delay: 5000
{"kind": "blobstore.metrics.reconcile", "name": "p41-{{newUuid}}", "enabled": true, "properties": {"blobstoreName": "default"}, "frequency": {"kind": "on-demand", "utcOffset": "+00:00"}}
HTTP 503
[Captures]
id503: jsonpath "$.errorId"
[Asserts]
header "Content-Type" contains "application/problem+json"
jsonpath "$.code" == "server.read-only"
jsonpath "$.detail" == "The server is in read-only mode; changes are refused for now."
jsonpath "$.errorId" matches /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/
header "X-Hangar-Error-Id" == {{id503}}

POST {{base}}/api/v1/tasks
X-XSRF-TOKEN: {{xsrf}}
{"kind": "blobstore.metrics.reconcile", "name": "p41-{{newUuid}}", "enabled": true, "properties": {"blobstoreName": "default"}, "frequency": {"kind": "on-demand", "utcOffset": "+00:00"}}
HTTP 503
[Captures]
id503b: jsonpath "$.errorId"
[Asserts]
jsonpath "$.code" == "server.read-only"
header "X-Hangar-Error-Id" == {{id503b}}
jsonpath "$.errorId" != {{id503}}

POST {{base}}/api/v1/read-only/release
X-XSRF-TOKEN: {{xsrf}}
HTTP 200
[Asserts]
jsonpath "$.frozen" == false

# La levée est vue par toutes les instances en 5 s au plus (D-009).
GET {{base}}/api/v1/status/writable
[Options]
delay: 5000
HTTP 200
[Asserts]
bytes count >= 0

GET {{base}}/api/v1/status/writable
HTTP 200
[Asserts]
bytes count >= 0
