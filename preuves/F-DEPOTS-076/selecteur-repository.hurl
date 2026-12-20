# F-DEPOTS-076, F-DEPOTS-132 (RG-DEPOTS-066, RG-DEPOTS-067, RG-FORMATS-012) : un utilisateur qui n'a qu'un privilège de sélecteur
# de contenu lit et dépose sur /repository/ les seuls chemins que le sélecteur accepte ; un autre chemin, ou une action que le
# privilège ne donne pas (suppression), est refusé (403) ; le sélecteur modifié vaut dès la requête
# suivante. Vérification rattrapage A, DEPOTS (2026-12-20).
POST {{base}}/api/v1/session
{"username": "{{utilisateur}}", "password": "{{mot_de_passe}}"}
HTTP 200
[Captures]
xsrf: cookie "XSRF-TOKEN"

POST {{base}}/api/v1/repositories
X-XSRF-TOKEN: {{xsrf}}
{"name": "preuve-sel-{{newUuid}}", "format": "raw", "kind": "hosted", "online": true, "storage": {"name": "default", "checkContentType": false}, "hosted": {"uploadPolicy": "ALLOW"}, "raw": {"contentDisposition": "INLINE"}}
HTTP 201
[Captures]
n: jsonpath "$.name"

PUT {{base}}/repository/{{n}}/docs/a.txt
[BasicAuth]
{{utilisateur}}: {{mot_de_passe}}
```
docs
```
HTTP 201

PUT {{base}}/repository/{{n}}/prive/b.txt
[BasicAuth]
{{utilisateur}}: {{mot_de_passe}}
```
prive
```
HTTP 201

POST {{base}}/api/v1/content-selectors
X-XSRF-TOKEN: {{xsrf}}
{"name": "preuve-docs-{{newUuid}}", "description": "Preuve", "expression": "format == \"raw\" and path =^ \"/docs/\""}
HTTP 201
[Captures]
s: jsonpath "$.name"

POST {{base}}/api/v1/security/privileges
X-XSRF-TOKEN: {{xsrf}}
{"name": "preuve-sel-{{newUuid}}", "description": "Preuve", "type": "repository-content-selector", "properties": {"contentSelector": "{{s}}", "format": "raw", "repository": "{{n}}", "actions": ["read", "add", "edit"]}}
HTTP 201
[Captures]
p: jsonpath "$.name"

POST {{base}}/api/v1/security/roles
X-XSRF-TOKEN: {{xsrf}}
{"id": "preuve-sel-{{newUuid}}", "name": "Preuve sel {{newUuid}}", "description": "Preuve", "source": "local", "privileges": ["{{p}}"], "roles": []}
HTTP 201
[Captures]
role: jsonpath "$.id"

POST {{base}}/api/v1/security/local-users
X-XSRF-TOKEN: {{xsrf}}
{"userId": "preuve-sel-{{newUuid}}", "firstName": "Preuve", "lastName": "Selecteur", "email": "preuve-sel@example.org", "status": "active", "password": "mot-de-passe-de-preuve", "roles": ["{{role}}"]}
HTTP 201
[Captures]
u: jsonpath "$.userId"

GET {{base}}/repository/{{n}}/docs/a.txt
[BasicAuth]
{{u}}: mot-de-passe-de-preuve
HTTP 200
[Asserts]
body contains "docs"

GET {{base}}/repository/{{n}}/prive/b.txt
[BasicAuth]
{{u}}: mot-de-passe-de-preuve
HTTP 403
[Asserts]
body not contains "prive"

PUT {{base}}/repository/{{n}}/docs/c.txt
[BasicAuth]
{{u}}: mot-de-passe-de-preuve
```
c
```
HTTP 201

PUT {{base}}/repository/{{n}}/prive/c.txt
[BasicAuth]
{{u}}: mot-de-passe-de-preuve
```
c
```
HTTP 403

DELETE {{base}}/repository/{{n}}/docs/c.txt
[BasicAuth]
{{u}}: mot-de-passe-de-preuve
HTTP 403

GET {{base}}/repository/{{n}}/docs/c.txt
[BasicAuth]
{{utilisateur}}: {{mot_de_passe}}
HTTP 200

PUT {{base}}/api/v1/content-selectors/{{s}}
X-XSRF-TOKEN: {{xsrf}}
{"description": "Preuve", "expression": "format == \"raw\" and path =^ \"/prive/\""}
HTTP 200

GET {{base}}/repository/{{n}}/docs/a.txt
[BasicAuth]
{{u}}: mot-de-passe-de-preuve
HTTP 403

GET {{base}}/repository/{{n}}/prive/b.txt
[BasicAuth]
{{u}}: mot-de-passe-de-preuve
HTTP 200
[Asserts]
body contains "prive"

DELETE {{base}}/api/v1/security/users/local/{{u}}
X-XSRF-TOKEN: {{xsrf}}
HTTP 204

DELETE {{base}}/api/v1/security/roles/{{role}}
X-XSRF-TOKEN: {{xsrf}}
HTTP 204

DELETE {{base}}/api/v1/security/privileges/{{p}}
X-XSRF-TOKEN: {{xsrf}}
HTTP 204

DELETE {{base}}/api/v1/content-selectors/{{s}}
X-XSRF-TOKEN: {{xsrf}}
HTTP 204

DELETE {{base}}/api/v1/repositories/{{n}}
X-XSRF-TOKEN: {{xsrf}}
HTTP 204
