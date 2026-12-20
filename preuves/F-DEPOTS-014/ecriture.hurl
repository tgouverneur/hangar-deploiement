# F-DEPOTS-014 : politique d'écriture d'un dépôt hosted : ALLOW_ONCE refuse de remplacer un fichier ; DENY refuse tout envoi.
# Les envois passent par /repository/ (identification Basic, comme un client).
POST {{base}}/api/v1/session
{"username": "{{utilisateur}}", "password": "{{mot_de_passe}}"}
HTTP 200
[Captures]
xsrf: cookie "XSRF-TOKEN"

POST {{base}}/api/v1/repositories
X-XSRF-TOKEN: {{xsrf}}
{"name": "preuve-{{newUuid}}", "format": "raw", "kind": "hosted", "online": true, "storage": {"name": "default", "checkContentType": false}, "hosted": {"uploadPolicy": "ALLOW_ONCE"}, "raw": {"contentDisposition": "INLINE"}}
HTTP 201
[Captures]
n: jsonpath "$.name"

GET {{base}}/api/v1/repositories/{{n}}
HTTP 200
[Asserts]
jsonpath "$.hosted.uploadPolicy" == "ALLOW_ONCE"

PUT {{base}}/repository/{{n}}/a.txt
[BasicAuth]
{{utilisateur}}: {{mot_de_passe}}
[Options]
retry: 30
retry-interval: 200
```
un
```
HTTP 201

PUT {{base}}/repository/{{n}}/a.txt
[BasicAuth]
{{utilisateur}}: {{mot_de_passe}}
```
deux
```
HTTP 400
[Asserts]
body contains "cannot be overwritten"

PUT {{base}}/api/v1/repositories/{{n}}
X-XSRF-TOKEN: {{xsrf}}
{"name": "{{n}}", "format": "raw", "kind": "hosted", "online": true, "storage": {"name": "default", "checkContentType": false}, "hosted": {"uploadPolicy": "DENY"}, "raw": {"contentDisposition": "INLINE"}}
HTTP 200
[Asserts]
jsonpath "$.hosted.uploadPolicy" == "DENY"

PUT {{base}}/repository/{{n}}/b.txt
[BasicAuth]
{{utilisateur}}: {{mot_de_passe}}
[Options]
retry: 30
retry-interval: 200
```
trois
```
HTTP 400

DELETE {{base}}/api/v1/repositories/{{n}}
X-XSRF-TOKEN: {{xsrf}}
HTTP 204
