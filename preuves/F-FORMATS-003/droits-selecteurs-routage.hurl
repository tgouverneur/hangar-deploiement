# F-FORMATS-003 : contrôle du droit à chaque requête sur /repository/ (RG-FORMATS-011 à -014, RG-DEPOTS-092) :
# un utilisateur sans aucun droit reçoit 403 (Q-CONTENU-008 : « sans droit ⇒ 403 ») ; de mauvais identifiants, 401 avec le
# défi Basic ; un privilège de sélecteur de contenu ouvre /public/ et pas /prive/ ; la règle de routage d'un proxy bloque
# le chemin (403 M50) sans contacter le distant, et un groupe saute ce membre pour servir le hosted suivant.
POST {{base}}/api/v1/session
{"username": "{{utilisateur}}", "password": "{{mot_de_passe}}"}
HTTP 200
[Captures]
xsrf: cookie "XSRF-TOKEN"

POST {{base}}/api/v1/repositories
X-XSRF-TOKEN: {{xsrf}}
{"name": "preuve-{{newUuid}}", "format": "raw", "kind": "hosted", "online": true, "storage": {"name": "default", "checkContentType": false}, "raw": {"contentDisposition": "INLINE"}, "hosted": {"uploadPolicy": "ALLOW"}}
HTTP 201
[Captures]
h: jsonpath "$.name"

PUT {{base}}/repository/{{h}}/public/c.txt
[BasicAuth]
{{utilisateur}}: {{mot_de_passe}}
[Options]
retry: 30
retry-interval: 200
```
public
```
HTTP 201

PUT {{base}}/repository/{{h}}/prive/d.txt
[BasicAuth]
{{utilisateur}}: {{mot_de_passe}}
```
prive
```
HTTP 201

PUT {{base}}/repository/{{h}}/bloque/e.txt
[BasicAuth]
{{utilisateur}}: {{mot_de_passe}}
```
servi par le hosted
```
HTTP 201

POST {{base}}/api/v1/content-selectors
X-XSRF-TOKEN: {{xsrf}}
{"name": "preuve-{{newUuid}}", "description": "Preuve", "expression": "format == \"raw\" and path =^ \"/public/\""}
HTTP 201
[Captures]
s: jsonpath "$.name"

POST {{base}}/api/v1/security/privileges
X-XSRF-TOKEN: {{xsrf}}
{"name": "preuve-{{newUuid}}", "description": "Preuve", "type": "repository-content-selector", "properties": {"contentSelector": "{{s}}", "format": "raw", "repository": "{{h}}", "actions": ["read"]}}
HTTP 201
[Captures]
p: jsonpath "$.name"

POST {{base}}/api/v1/security/roles
X-XSRF-TOKEN: {{xsrf}}
{"id": "preuve-selection-{{newUuid}}", "name": "Preuve selection {{newUuid}}", "description": "Preuve", "source": "local", "privileges": ["{{p}}"], "roles": []}
HTTP 201
[Captures]
role: jsonpath "$.id"

POST {{base}}/api/v1/security/local-users
X-XSRF-TOKEN: {{xsrf}}
{"userId": "preuve-{{newUuid}}", "firstName": "Preuve", "lastName": "Selection", "email": "preuve-selection@example.org", "status": "active", "password": "mot-de-passe-de-preuve", "roles": ["{{role}}"]}
HTTP 201
[Captures]
u: jsonpath "$.userId"

# Utilisateur « sans droit » sur ce dépôt : son seul privilège porte sur un autre dépôt (demo-raw).
POST {{base}}/api/v1/security/privileges
X-XSRF-TOKEN: {{xsrf}}
{"name": "preuve-{{newUuid}}", "description": "Preuve", "type": "repository-view", "properties": {"format": "raw", "repository": "demo-raw", "actions": ["read"]}}
HTTP 201
[Captures]
p2: jsonpath "$.name"

POST {{base}}/api/v1/security/roles
X-XSRF-TOKEN: {{xsrf}}
{"id": "preuve-autre-{{newUuid}}", "name": "Preuve autre {{newUuid}}", "description": "Preuve", "source": "local", "privileges": ["{{p2}}"], "roles": []}
HTTP 201
[Captures]
role2: jsonpath "$.id"

POST {{base}}/api/v1/security/local-users
X-XSRF-TOKEN: {{xsrf}}
{"userId": "preuve-{{newUuid}}", "firstName": "Preuve", "lastName": "Sans droit", "email": "preuve-sans-droit@example.org", "status": "active", "password": "mot-de-passe-de-preuve", "roles": ["{{role2}}"]}
HTTP 201
[Captures]
sans: jsonpath "$.userId"

# Sélecteur : /public/ lu, /prive/ refusé (403, authentifié), écriture refusée (le privilège ne donne que read).
GET {{base}}/repository/{{h}}/public/c.txt
[BasicAuth]
{{u}}: mot-de-passe-de-preuve
[Options]
retry: 20
retry-interval: 300
HTTP 200
[Asserts]
body contains "public"

GET {{base}}/repository/{{h}}/prive/d.txt
[BasicAuth]
{{u}}: mot-de-passe-de-preuve
HTTP 403

PUT {{base}}/repository/{{h}}/public/f.txt
[BasicAuth]
{{u}}: mot-de-passe-de-preuve
```
refuse
```
HTTP 403

# Sans aucun droit : 403, jamais le contenu.
GET {{base}}/repository/{{h}}/public/c.txt
[BasicAuth]
{{sans}}: mot-de-passe-de-preuve
HTTP 403
[Asserts]
body not contains "public\n"

# Identifiants refusés : 401 avec le défi, même si l'accès anonyme est actif.
GET {{base}}/repository/{{h}}/public/c.txt
[BasicAuth]
{{u}}: mauvais-mot-de-passe
HTTP 401
[Asserts]
header "WWW-Authenticate" contains "Basic"

# Règle de routage sur un proxy (distant injoignable : prouve qu'il n'est pas contacté).
POST {{base}}/api/v1/routing-rules
X-XSRF-TOKEN: {{xsrf}}
{"name": "preuve-{{newUuid}}", "description": "Preuve", "mode": "BLOCK", "matchers": ["^/bloque/.*"]}
HTTP 201
[Captures]
r: jsonpath "$.name"

POST {{base}}/api/v1/repositories
X-XSRF-TOKEN: {{xsrf}}
{"name": "preuve-{{newUuid}}", "format": "raw", "kind": "proxy", "online": true, "routingRule": "{{r}}", "storage": {"name": "default", "checkContentType": false}, "raw": {"contentDisposition": "INLINE"}, "proxy": {"remoteUrl": "http://127.0.0.1:1/", "componentMaxAgeMinutes": 1440, "metadataMaxAgeMinutes": 1440}, "negativeCache": {"enabled": false, "ttlMinutes": 1440}, "httpClient": {"blocked": false, "autoBlock": false}}
HTTP 201
[Captures]
x: jsonpath "$.name"

GET {{base}}/repository/{{x}}/bloque/e.txt
[BasicAuth]
{{utilisateur}}: {{mot_de_passe}}
[Options]
retry: 20
retry-interval: 300
HTTP 403
[Asserts]
body contains "routing rule"

POST {{base}}/api/v1/repositories
X-XSRF-TOKEN: {{xsrf}}
{"name": "preuve-{{newUuid}}", "format": "raw", "kind": "group", "online": true, "storage": {"name": "default", "checkContentType": false}, "raw": {"contentDisposition": "INLINE"}, "group": {"memberNames": ["{{x}}", "{{h}}"]}}
HTTP 201
[Captures]
g: jsonpath "$.name"

GET {{base}}/repository/{{g}}/bloque/e.txt
[BasicAuth]
{{utilisateur}}: {{mot_de_passe}}
[Options]
retry: 20
retry-interval: 300
HTTP 200
[Asserts]
body contains "servi par le hosted"

DELETE {{base}}/api/v1/repositories/{{g}}
X-XSRF-TOKEN: {{xsrf}}
HTTP 204

DELETE {{base}}/api/v1/repositories/{{x}}
X-XSRF-TOKEN: {{xsrf}}
HTTP 204

DELETE {{base}}/api/v1/routing-rules/{{r}}
X-XSRF-TOKEN: {{xsrf}}
HTTP 204

DELETE {{base}}/api/v1/security/users/local/{{sans}}
X-XSRF-TOKEN: {{xsrf}}
HTTP 204

DELETE {{base}}/api/v1/security/roles/{{role2}}
X-XSRF-TOKEN: {{xsrf}}
HTTP 204

DELETE {{base}}/api/v1/security/privileges/{{p2}}
X-XSRF-TOKEN: {{xsrf}}
HTTP 204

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

DELETE {{base}}/api/v1/repositories/{{h}}
X-XSRF-TOKEN: {{xsrf}}
HTTP 204
