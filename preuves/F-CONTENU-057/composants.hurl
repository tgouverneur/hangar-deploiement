# F-CONTENU-057 : API des composants : lister par dépôt, lire, supprimer (puis 404) ; un composant déposé par un client sur
# /repository/ y est aussi (un seul contenu).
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

POST {{base}}/api/v1/components?repository={{n}}
X-XSRF-TOKEN: {{xsrf}}
[MultipartFormData]
raw.directory: docs
raw.asset1: file,a.txt; text/plain
raw.asset1.filename: a.txt
HTTP 201

PUT {{base}}/repository/{{n}}/bin/client.txt
Content-Type: text/plain
[BasicAuth]
{{utilisateur}}: {{mot_de_passe}}
[Options]
retry: 30
retry-interval: 200
```
client
```
HTTP 201

GET {{base}}/api/v1/components?repository={{n}}
HTTP 200
[Captures]
c: jsonpath "$.items[0].id"
[Asserts]
jsonpath "$.items" count == 2
jsonpath "$.items[*].name" contains "bin/client.txt"

GET {{base}}/api/v1/components/{{c}}
HTTP 200
[Asserts]
jsonpath "$.repository" == "{{n}}"

DELETE {{base}}/api/v1/components/{{c}}
X-XSRF-TOKEN: {{xsrf}}
HTTP 204

GET {{base}}/api/v1/components/{{c}}
HTTP 404

DELETE {{base}}/api/v1/repositories/{{n}}
X-XSRF-TOKEN: {{xsrf}}
HTTP 204
