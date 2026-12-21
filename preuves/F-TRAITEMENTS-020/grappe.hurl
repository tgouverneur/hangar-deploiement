# F-TRAITEMENTS-020 : synchronisation des tâches entre les instances (X-002, D-009, RG-TRAITEMENTS-040, cas T36). Le
# répartiteur n'a pas d'affinité et alterne les instances : quatre lectures de suite passent par les deux. Une tâche créée
# est lue partout ; désactivée, elle est vue « Off » partout en 5 s au plus ; relancée après réactivation, son dernier
# résultat est le même partout ; supprimée, elle n'existe plus nulle part. Stockage demo-move de la démonstration.
POST {{base}}/api/v1/session
{
  "username": "{{utilisateur}}",
  "password": "{{mot_de_passe}}"
}
HTTP 200
[Captures]
xsrf: cookie "XSRF-TOKEN"

POST {{base}}/api/v1/tasks
X-XSRF-TOKEN: {{xsrf}}
{
  "kind": "blobstore.metrics.reconcile",
  "name": "p20-{{newUuid}}",
  "enabled": true,
  "properties": { "blobstoreName": "demo-move" },
  "frequency": { "kind": "on-demand", "utcOffset": "+00:00" }
}
HTTP 201
[Captures]
id: jsonpath "$.id"
nom: jsonpath "$.name"

GET {{base}}/api/v1/tasks/{{id}}
HTTP 200
[Asserts]
jsonpath "$.name" == "{{nom}}"
jsonpath "$.enabled" == true

GET {{base}}/api/v1/tasks/{{id}}
HTTP 200
[Asserts]
jsonpath "$.name" == "{{nom}}"

GET {{base}}/api/v1/tasks?q={{nom}}
HTTP 200
[Asserts]
jsonpath "$.items[0].id" == "{{id}}"

GET {{base}}/api/v1/tasks?q={{nom}}
HTTP 200
[Asserts]
jsonpath "$.items[0].id" == "{{id}}"

PUT {{base}}/api/v1/tasks/{{id}}
X-XSRF-TOKEN: {{xsrf}}
{
  "name": "{{nom}}-off",
  "enabled": false,
  "properties": { "blobstoreName": "demo-move" },
  "frequency": { "kind": "on-demand", "utcOffset": "+00:00" }
}
HTTP 200
[Asserts]
jsonpath "$.enabled" == false

# En 5 s au plus (D-009), puis quatre lectures de suite : désactivée partout.
GET {{base}}/api/v1/tasks/{{id}}
[Options]
retry: 10
retry-interval: 500
HTTP 200
[Asserts]
jsonpath "$.enabled" == false

GET {{base}}/api/v1/tasks/{{id}}
HTTP 200
[Asserts]
jsonpath "$.enabled" == false
jsonpath "$.name" == "{{nom}}-off"

GET {{base}}/api/v1/tasks/{{id}}
HTTP 200
[Asserts]
jsonpath "$.enabled" == false
jsonpath "$.name" == "{{nom}}-off"

GET {{base}}/api/v1/tasks/{{id}}
HTTP 200
[Asserts]
jsonpath "$.enabled" == false

# Désactivée : le lancement est refusé, quelle que soit l'instance qui reçoit la demande (RG-TRAITEMENTS-030).
POST {{base}}/api/v1/tasks/{{id}}/run
X-XSRF-TOKEN: {{xsrf}}
HTTP 409

POST {{base}}/api/v1/tasks/{{id}}/run
X-XSRF-TOKEN: {{xsrf}}
HTTP 409

PUT {{base}}/api/v1/tasks/{{id}}
X-XSRF-TOKEN: {{xsrf}}
{
  "name": "{{nom}}",
  "enabled": true,
  "properties": { "blobstoreName": "demo-move" },
  "frequency": { "kind": "on-demand", "utcOffset": "+00:00" }
}
HTTP 200

POST {{base}}/api/v1/tasks/{{id}}/run
X-XSRF-TOKEN: {{xsrf}}
[Options]
retry: 10
retry-interval: 500
HTTP 200

GET {{base}}/api/v1/tasks/{{id}}
[Options]
retry: 20
retry-interval: 500
HTTP 200
[Asserts]
jsonpath "$.lastRun.outcome" == "succeeded"

GET {{base}}/api/v1/tasks/{{id}}
HTTP 200
[Asserts]
jsonpath "$.lastRun.outcome" == "succeeded"

GET {{base}}/api/v1/tasks/{{id}}
HTTP 200
[Asserts]
jsonpath "$.lastRun.outcome" == "succeeded"

DELETE {{base}}/api/v1/tasks/{{id}}
X-XSRF-TOKEN: {{xsrf}}
HTTP 204

GET {{base}}/api/v1/tasks/{{id}}
HTTP 404

GET {{base}}/api/v1/tasks/{{id}}
HTTP 404

GET {{base}}/api/v1/tasks/{{id}}
HTTP 404

GET {{base}}/api/v1/tasks?q={{nom}}
HTTP 200
[Asserts]
jsonpath "$.items" count == 0
