# F-FORMATS-007 : date de dernier téléchargement : vide avant, posée par un GET sur /repository/ (base partagée par les
# instances), lue dans le détail du fichier (CONTENU, même contenu depuis la vérification de la vague 3).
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

PUT {{base}}/repository/{{n}}/a.txt
Content-Type: text/plain
[BasicAuth]
{{utilisateur}}: {{mot_de_passe}}
[Options]
retry: 30
retry-interval: 200
```
un
```
HTTP 201

GET {{base}}/api/v1/search/assets?repository={{n}}
HTTP 200
[Captures]
a: jsonpath "$.items[0].id"
[Asserts]
jsonpath "$.items[0].lastDownloaded" == null

GET {{base}}/repository/{{n}}/a.txt
[BasicAuth]
{{utilisateur}}: {{mot_de_passe}}
HTTP 200

GET {{base}}/api/v1/assets/{{a}}
HTTP 200
[Asserts]
jsonpath "$.lastDownloaded" exists
jsonpath "$.lastDownloaded" != null

DELETE {{base}}/api/v1/repositories/{{n}}
X-XSRF-TOKEN: {{xsrf}}
HTTP 204
