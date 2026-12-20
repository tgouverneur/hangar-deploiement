# F-FORMATS-001 : accès aux dépôts sur /repository/<nom>/… : envoi (PUT), lecture (GET, HEAD), suppression (DELETE) par un
# client identifié en Basic ; un dépôt inconnu répond 404 ; sans identification, un envoi est refusé (401).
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

PUT {{base}}/repository/{{n}}/docs/a.txt
Content-Type: text/plain
[BasicAuth]
{{utilisateur}}: {{mot_de_passe}}
[Options]
retry: 30
retry-interval: 200
```
bonjour
```
HTTP 201

GET {{base}}/repository/{{n}}/docs/a.txt
[BasicAuth]
{{utilisateur}}: {{mot_de_passe}}
HTTP 200
[Asserts]
body == "bonjour\n"
header "ETag" exists

HEAD {{base}}/repository/{{n}}/docs/a.txt
[BasicAuth]
{{utilisateur}}: {{mot_de_passe}}
HTTP 200
[Asserts]
header "Content-Length" == "8"

PUT {{base}}/repository/{{n}}/docs/b.txt
```
anonyme
```
HTTP 401

GET {{base}}/repository/inconnu-preuve-depot/a.txt
[BasicAuth]
{{utilisateur}}: {{mot_de_passe}}
HTTP 404

DELETE {{base}}/repository/{{n}}/docs/a.txt
[BasicAuth]
{{utilisateur}}: {{mot_de_passe}}
HTTP 204

GET {{base}}/repository/{{n}}/docs/a.txt
[BasicAuth]
{{utilisateur}}: {{mot_de_passe}}
HTTP 404

DELETE {{base}}/api/v1/repositories/{{n}}
X-XSRF-TOKEN: {{xsrf}}
HTTP 204
