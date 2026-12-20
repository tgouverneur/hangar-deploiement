# F-DEPOTS-096 (RG-DEPOTS-088, RG-DEPOTS-092, RG-DEPOTS-093) : sur /repository/, un chemin bloqué par la règle de routage d'un
# proxy est refusé (403, message de la règle) sans contacter le distant ; le chemin est testé avec ses paramètres ; dans un
# groupe, le proxy dont la règle bloque le chemin est sauté et le membre suivant répond ; la règle changée vaut dès la requête
# suivante. Le distant (adresse .invalid, RFC 2606) n'existe pas : un appel vers lui ne rendrait jamais 403.
# Vérification rattrapage A, DEPOTS (2026-12-20).
POST {{base}}/api/v1/session
{"username": "{{utilisateur}}", "password": "{{mot_de_passe}}"}
HTTP 200
[Captures]
xsrf: cookie "XSRF-TOKEN"

POST {{base}}/api/v1/routing-rules
X-XSRF-TOKEN: {{xsrf}}
{"name": "preuve-bloque-{{newUuid}}", "description": "Preuve", "mode": "BLOCK", "matchers": [".*/interdit/.*", ".*\\?secret=.*"]}
HTTP 201
[Captures]
r: jsonpath "$.name"

POST {{base}}/api/v1/repositories
X-XSRF-TOKEN: {{xsrf}}
{"name": "preuve-rr-{{newUuid}}", "format": "raw", "kind": "proxy", "online": true, "storage": {"name": "default", "checkContentType": false}, "proxy": {"remoteUrl": "http://distant.invalid/rr/", "componentMaxAgeMinutes": 1440, "metadataMaxAgeMinutes": 1440}, "negativeCache": {"enabled": false, "ttlMinutes": 1440}, "httpClient": {"blocked": false, "autoBlock": false, "connection": null, "authentication": null}, "routingRule": "{{r}}", "raw": {"contentDisposition": "INLINE"}}
HTTP 201
[Captures]
p: jsonpath "$.name"

POST {{base}}/api/v1/repositories
X-XSRF-TOKEN: {{xsrf}}
{"name": "preuve-rrh-{{newUuid}}", "format": "raw", "kind": "hosted", "online": true, "storage": {"name": "default", "checkContentType": false}, "hosted": {"uploadPolicy": "ALLOW"}, "raw": {"contentDisposition": "INLINE"}}
HTTP 201
[Captures]
h: jsonpath "$.name"

PUT {{base}}/repository/{{h}}/interdit/x.txt
[BasicAuth]
{{utilisateur}}: {{mot_de_passe}}
```
du membre suivant
```
HTTP 201

POST {{base}}/api/v1/repositories
X-XSRF-TOKEN: {{xsrf}}
{"name": "preuve-rrg-{{newUuid}}", "format": "raw", "kind": "group", "online": true, "storage": {"name": "default", "checkContentType": false}, "group": {"memberNames": ["{{p}}", "{{h}}"]}, "raw": {"contentDisposition": "INLINE"}}
HTTP 201
[Captures]
g: jsonpath "$.name"

GET {{base}}/repository/{{p}}/interdit/x.txt
[BasicAuth]
{{utilisateur}}: {{mot_de_passe}}
HTTP 403
[Asserts]
body contains "routing rule"

HEAD {{base}}/repository/{{p}}/interdit/x.txt
[BasicAuth]
{{utilisateur}}: {{mot_de_passe}}
HTTP 403

GET {{base}}/repository/{{p}}/ok.txt?secret=1
[BasicAuth]
{{utilisateur}}: {{mot_de_passe}}
HTTP 403
[Asserts]
body contains "routing rule"

GET {{base}}/repository/{{p}}/ok.txt
[BasicAuth]
{{utilisateur}}: {{mot_de_passe}}
HTTP *
[Asserts]
status != 403

GET {{base}}/repository/{{g}}/interdit/x.txt
[BasicAuth]
{{utilisateur}}: {{mot_de_passe}}
HTTP 200
[Asserts]
body contains "du membre suivant"

PUT {{base}}/api/v1/routing-rules/{{r}}
X-XSRF-TOKEN: {{xsrf}}
{"name": "{{r}}", "description": "Preuve", "mode": "BLOCK", "matchers": ["^/rien$"]}
HTTP 200

GET {{base}}/repository/{{p}}/interdit/x.txt
[BasicAuth]
{{utilisateur}}: {{mot_de_passe}}
HTTP *
[Asserts]
status != 403

DELETE {{base}}/api/v1/repositories/{{g}}
X-XSRF-TOKEN: {{xsrf}}
HTTP 204

DELETE {{base}}/api/v1/repositories/{{p}}
X-XSRF-TOKEN: {{xsrf}}
HTTP 204

DELETE {{base}}/api/v1/repositories/{{h}}
X-XSRF-TOKEN: {{xsrf}}
HTTP 204

DELETE {{base}}/api/v1/routing-rules/{{r}}
X-XSRF-TOKEN: {{xsrf}}
HTTP 204
