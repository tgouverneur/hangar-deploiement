# F-DEPOTS-134 (même parcours que F-DEPOTS-133) : cycle de vie d'un dépôt et propagation de sa configuration : créé, il sert aussitôt (l'autre
# instance en 5 s au plus : exigences/X-002/vague3.py) ; modifié, la modification s'applique ; supprimé, il ne sert plus.
POST {{base}}/api/v1/session
{"username": "{{utilisateur}}", "password": "{{mot_de_passe}}"}
HTTP 200
[Captures]
xsrf: cookie "XSRF-TOKEN"
[Asserts]
jsonpath "$.authenticated" == true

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
deux
```
HTTP 400

DELETE {{base}}/api/v1/repositories/{{n}}
X-XSRF-TOKEN: {{xsrf}}
HTTP 204

GET {{base}}/repository/{{n}}/a.txt
[BasicAuth]
{{utilisateur}}: {{mot_de_passe}}
[Options]
retry: 30
retry-interval: 200
HTTP 404
