# F-STOCKAGE-006 : stockage File, chemin sur disque (relatif au dossier des stockages) enregistré et relu ; même scénario que F-STOCKAGE-034.
POST {{base}}/api/v1/session
{
  "username": "{{utilisateur}}",
  "password": "{{mot_de_passe}}"
}
HTTP 200
[Captures]
xsrf: cookie "XSRF-TOKEN"
[Asserts]
jsonpath "$.authenticated" == true
POST {{base}}/api/v1/storages
X-XSRF-TOKEN: {{xsrf}}
{ "kind": "file", "name": "DEFAULT", "usageAlert": null, "file": { "path": "autre" } }
HTTP 409
[Asserts]
header "Content-Type" contains "application/problem+json"

POST {{base}}/api/v1/storages
X-XSRF-TOKEN: {{xsrf}}
{ "kind": "file", "name": "p34-{{newUuid}}", "usageAlert": null, "file": { "path": "p34-{{newUuid}}" } }
HTTP 201
[Captures]
nom: jsonpath "$.name"
[Asserts]
jsonpath "$.kind" == "file"
jsonpath "$.file.path" startsWith "p34-"

# Un stockage créé est mis en marche par les deux instances en 5 s au plus (D-009) : attendu sur l'une puis l'autre.
GET {{base}}/api/v1/storages/{{nom}}
[Options]
retry: 10
retry-interval: 500
HTTP 200
[Asserts]
jsonpath "$.status" == "running"

GET {{base}}/api/v1/storages/{{nom}}
[Options]
retry: 10
retry-interval: 500
HTTP 200
[Asserts]
jsonpath "$.status" == "running"

GET {{base}}/api/v1/storages/{{nom}}
HTTP 200
[Asserts]
jsonpath "$.name" == "{{nom}}"
jsonpath "$.status" == "running"

DELETE {{base}}/api/v1/storages/{{nom}}
X-XSRF-TOKEN: {{xsrf}}
HTTP 204
[Asserts]
bytes count == 0
