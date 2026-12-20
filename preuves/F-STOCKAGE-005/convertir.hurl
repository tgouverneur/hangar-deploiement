# F-STOCKAGE-005 : promouvoir un stockage en groupe : il devient Group, ses fichiers restent dans le stockage renommé.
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
{ "kind": "file", "name": "p5-{{newUuid}}", "usageAlert": null, "file": { "path": "p5-{{newUuid}}" } }
HTTP 201
[Captures]
nom: jsonpath "$.name"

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

POST {{base}}/api/v1/storages/{{nom}}/convert-to-group
X-XSRF-TOKEN: {{xsrf}}
{ "newName": "{{nom}}-original" }
HTTP 200
[Asserts]
jsonpath "$.kind" == "group"
jsonpath "$.group.members" includes "{{nom}}-original"

GET {{base}}/api/v1/storages/{{nom}}-original
HTTP 200
[Asserts]
jsonpath "$.kind" == "file"
jsonpath "$.file.path" startsWith "p5-"

DELETE {{base}}/api/v1/storages/{{nom}}
X-XSRF-TOKEN: {{xsrf}}
HTTP 204
[Asserts]
bytes count == 0

DELETE {{base}}/api/v1/storages/{{nom}}-original
X-XSRF-TOKEN: {{xsrf}}
HTTP 204
[Asserts]
bytes count == 0
