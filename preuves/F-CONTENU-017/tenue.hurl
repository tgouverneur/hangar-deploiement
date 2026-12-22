# F-CONTENU-017 : l'arbre est tenu à jour au fil des dépôts et des suppressions, jamais suspendu (RG-CONTENU-034, 035, 036 ;
# RG-CONTENU-037 retirée, Q-CONTENU-010, E-CONTENU-004) : un fichier déposé par un client (PUT) est aussitôt dans l'arbre ;
# un fichier supprimé en sort, et ses dossiers restés vides sont élagués aussitôt (réglage par défaut).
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

PUT {{base}}/repository/{{n}}/docs/v1/a.txt
Content-Type: text/plain
[BasicAuth]
{{utilisateur}}: {{mot_de_passe}}
```
contenu de a
```
HTTP 201

PUT {{base}}/repository/{{n}}/docs/b.txt
Content-Type: text/plain
[BasicAuth]
{{utilisateur}}: {{mot_de_passe}}
```
contenu de b
```
HTTP 201

# Ajout : les nœuds sont là dès la réponse du dépôt.
GET {{base}}/api/v1/browse/repositories/{{n}}/tree?path=docs
HTTP 200
[Asserts]
jsonpath "$.items[*].name" contains "v1"
jsonpath "$.items[*].name" contains "b.txt"

GET {{base}}/api/v1/browse/repositories/{{n}}/tree?path=docs/v1
HTTP 200
[Asserts]
jsonpath "$.items[0].name" == "a.txt"
jsonpath "$.items[0].type" == "asset"

GET {{base}}/api/v1/assets?repository={{n}}
HTTP 200
[Captures]
a: jsonpath "$.items[?(@.path == '/docs/v1/a.txt')].id" nth 0
b: jsonpath "$.items[?(@.path == '/docs/b.txt')].id" nth 0

# Retrait : a.txt sort, le dossier v1 resté vide est élagué ; docs reste (il porte b.txt).
DELETE {{base}}/api/v1/assets/{{a}}
X-XSRF-TOKEN: {{xsrf}}
HTTP 204

GET {{base}}/api/v1/browse/repositories/{{n}}/tree?path=docs
HTTP 200
[Asserts]
jsonpath "$.items" count == 1
jsonpath "$.items[0].name" == "b.txt"

# Dernier fichier retiré : plus aucun dossier à la racine.
DELETE {{base}}/api/v1/assets/{{b}}
X-XSRF-TOKEN: {{xsrf}}
HTTP 204

GET {{base}}/api/v1/browse/repositories/{{n}}/tree
HTTP 200
[Asserts]
jsonpath "$.items" count == 0

DELETE {{base}}/api/v1/repositories/{{n}}
X-XSRF-TOKEN: {{xsrf}}
HTTP 204
