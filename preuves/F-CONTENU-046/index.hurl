# F-CONTENU-046 : index de recherche tenu à jour à chaque changement de contenu, par l'API d'envoi et par un client sur
# /repository/ : trouvé aussitôt, plus trouvé après suppression.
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

PUT {{base}}/repository/{{n}}/docs/client.txt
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

GET {{base}}/api/v1/search/components?repository={{n}}&q=client.txt
HTTP 200
[Asserts]
jsonpath "$.items" count == 1

DELETE {{base}}/repository/{{n}}/docs/client.txt
[BasicAuth]
{{utilisateur}}: {{mot_de_passe}}
HTTP 204

GET {{base}}/api/v1/search/components?repository={{n}}&q=client.txt
HTTP 200
[Asserts]
jsonpath "$.items" count == 0

DELETE {{base}}/api/v1/repositories/{{n}}
X-XSRF-TOKEN: {{xsrf}}
HTTP 204
