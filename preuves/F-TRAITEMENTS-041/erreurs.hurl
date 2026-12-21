# F-TRAITEMENTS-041 : réponses d'erreur de l'API (RG-TRAITEMENTS-069, RG-TRAITEMENTS-070) : problème RFC 9457 avec code,
# detail et identifiant de suivi (errorId, un UUID, répété dans l'en-tête X-Hangar-Error-Id ; journalisé par l'instance) ;
# 401 auth.required avec WWW-Authenticate sans identité ; 400 request.malformed pour un corps illisible, sans texte
# interne ; 404 pour une tâche inconnue ; 403 auth.forbidden pour un utilisateur connecté sans le droit (bob, demo-ops,
# lecture seule) ; 503 server.read-only pendant le gel : gel.hurl (vérification du rattrapage E).
# Un 500 n'est pas provoquable de l'extérieur : ErreursApiTest (serveur).
GET {{base}}/api/v1/tasks
HTTP 401
[Captures]
id401: jsonpath "$.errorId"
[Asserts]
header "Content-Type" contains "application/problem+json"
header "WWW-Authenticate" exists
jsonpath "$.code" == "auth.required"
jsonpath "$.errorId" matches /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/
header "X-Hangar-Error-Id" == {{id401}}

POST {{base}}/api/v1/tasks
Content-Type: application/json
[BasicAuth]
{{utilisateur}}: {{mot_de_passe}}
```
{"kind": 
```
HTTP 400
[Captures]
id400: jsonpath "$.errorId"
[Asserts]
jsonpath "$.code" == "request.malformed"
jsonpath "$.detail" == "The request could not be read."
body not contains "Jackson"
body not contains "Unexpected"
jsonpath "$.errorId" matches /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/
header "X-Hangar-Error-Id" == {{id400}}
jsonpath "$.errorId" != {{id401}}

GET {{base}}/api/v1/tasks/3f1c2b4a-6d5e-4f7a-8b9c-0d1e2f3a4b5c
[BasicAuth]
{{utilisateur}}: {{mot_de_passe}}
HTTP 404
[Captures]
id404: jsonpath "$.errorId"
[Asserts]
jsonpath "$.code" == "traitements.task.not-found"
header "X-Hangar-Error-Id" == {{id404}}
jsonpath "$.errorId" != {{id400}}

POST {{base}}/api/v1/tasks
Content-Type: application/json
[BasicAuth]
bob: demo-bob-2026
```
{"kind": "blobstore.metrics.reconcile", "name": "p41-{{newUuid}}", "enabled": true, "properties": {"blobstoreName": "default"}, "frequency": {"kind": "on-demand", "utcOffset": "+00:00"}}
```
HTTP 403
[Captures]
id403: jsonpath "$.errorId"
[Asserts]
header "Content-Type" contains "application/problem+json"
jsonpath "$.code" == "auth.forbidden"
jsonpath "$.errorId" matches /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/
header "X-Hangar-Error-Id" == {{id403}}
jsonpath "$.errorId" != {{id404}}
