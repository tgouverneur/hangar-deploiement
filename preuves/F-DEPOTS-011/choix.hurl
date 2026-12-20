# F-DEPOTS-011 : références aux dépôts dans les listes de choix (champs des tâches et des capacités) : tous les dépôts, ou
# sans les groupes ; un dépôt créé y entre, supprimé il en sort.
POST {{base}}/api/v1/session
{"username": "{{utilisateur}}", "password": "{{mot_de_passe}}"}
HTTP 200
[Captures]
xsrf: cookie "XSRF-TOKEN"

POST {{base}}/api/v1/repositories
X-XSRF-TOKEN: {{xsrf}}
{"name": "preuve-{{newUuid}}", "format": "raw", "kind": "hosted", "online": true, "storage": {"name": "default", "checkContentType": false}, "hosted": {"uploadPolicy": "ALLOW"}, "raw": {"contentDisposition": "INLINE"}}
HTTP 201
[Captures]
n: jsonpath "$.name"

GET {{base}}/api/v1/choices/repositories?entries=all
[Options]
retry: 20
retry-interval: 300
HTTP 200
[Asserts]
jsonpath "$[*].id" contains "{{n}}"

GET {{base}}/api/v1/choices/repositories?type=!group&facet=browse&entries=all
HTTP 200
[Asserts]
jsonpath "$[*].id" not contains "maven-public"
jsonpath "$[*].id" contains "demo-raw"

DELETE {{base}}/api/v1/repositories/{{n}}
X-XSRF-TOKEN: {{xsrf}}
HTTP 204

GET {{base}}/api/v1/choices/repositories?entries=all
[Options]
retry: 20
retry-interval: 300
HTTP 200
[Asserts]
jsonpath "$[*].id" not contains "{{n}}"
