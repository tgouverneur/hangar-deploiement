# F-FORMATS-013 : détection du type de contenu et validation stricte : un dépôt qui la demande refuse un fichier dont le
# contenu ne correspond pas à son nom (HTML envoyé en .jar) ; sans validation stricte, il l'accepte.
POST {{base}}/api/v1/session
{"username": "{{utilisateur}}", "password": "{{mot_de_passe}}"}
HTTP 200
[Captures]
xsrf: cookie "XSRF-TOKEN"

POST {{base}}/api/v1/repositories
X-XSRF-TOKEN: {{xsrf}}
{"name": "preuve-{{newUuid}}", "format": "raw", "kind": "hosted", "online": true, "storage": {"name": "default", "checkContentType": true}, "hosted": {"uploadPolicy": "ALLOW"}, "raw": {"contentDisposition": "INLINE"}}
HTTP 201
[Captures]
s: jsonpath "$.name"

PUT {{base}}/repository/{{s}}/lib.jar
Content-Type: application/java-archive
[BasicAuth]
{{utilisateur}}: {{mot_de_passe}}
[Options]
retry: 30
retry-interval: 200
```
<html><body>pas un jar</body></html>
```
HTTP 400
[Asserts]
body contains "lib.jar"

POST {{base}}/api/v1/repositories
X-XSRF-TOKEN: {{xsrf}}
{"name": "preuve-{{newUuid}}", "format": "raw", "kind": "hosted", "online": true, "storage": {"name": "default", "checkContentType": false}, "hosted": {"uploadPolicy": "ALLOW"}, "raw": {"contentDisposition": "INLINE"}}
HTTP 201
[Captures]
n: jsonpath "$.name"

PUT {{base}}/repository/{{n}}/lib.jar
Content-Type: application/java-archive
[BasicAuth]
{{utilisateur}}: {{mot_de_passe}}
[Options]
retry: 30
retry-interval: 200
```
<html><body>pas un jar</body></html>
```
HTTP 201
[Asserts]
status == 201

DELETE {{base}}/api/v1/repositories/{{n}}
X-XSRF-TOKEN: {{xsrf}}
HTTP 204

DELETE {{base}}/api/v1/repositories/{{s}}
X-XSRF-TOKEN: {{xsrf}}
HTTP 204
