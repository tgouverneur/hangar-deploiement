# F-FORMATS-008 : erreurs des requêtes de dépôt : fichier absent → 404 (page HTML pour un navigateur) ; envoi vers un groupe
# → 405 (lecture seule), jamais un faux succès ; méthode non permise → 405.
POST {{base}}/api/v1/session
{"username": "{{utilisateur}}", "password": "{{mot_de_passe}}"}
HTTP 200
[Captures]
xsrf: cookie "XSRF-TOKEN"

GET {{base}}/repository/demo-raw/absent-preuve.txt
Accept: text/html
[BasicAuth]
{{utilisateur}}: {{mot_de_passe}}
HTTP 404
[Asserts]
header "Content-Type" contains "text/html"

PUT {{base}}/repository/demo-maven-group/com/example/x/1.0/x-1.0.jar
Content-Type: text/plain
[BasicAuth]
{{utilisateur}}: {{mot_de_passe}}
```
PK
```
HTTP 405

POST {{base}}/repository/demo-raw/docs/guide.txt
[BasicAuth]
{{utilisateur}}: {{mot_de_passe}}
HTTP 405
