# F-FORMATS-078 : proxy npm du registre public (registry.npmjs.org, D-003) comme npm install : document d'un paquet sans
# portée (ms) et d'un paquet à portée (@types/ms, demandé au distant avec %2f, RG-FORMATS-129), tarball réécrit vers le
# proxy, archive récupérée (gzip) et mise en cache avec son composant (portée, nom, version : D-023) ; publication
# refusée (proxy en lecture seule) ; paquet inconnu : 404.
POST {{base}}/api/v1/session
{"username": "{{utilisateur}}", "password": "{{mot_de_passe}}"}
HTTP 200
[Captures]
xsrf: cookie "XSRF-TOKEN"

POST {{base}}/api/v1/repositories
X-XSRF-TOKEN: {{xsrf}}
{"name": "preuve-npmp-{{newUuid}}", "format": "npm", "kind": "proxy", "online": true, "storage": {"name": "default", "checkContentType": false}, "proxy": {"remoteUrl": "https://registry.npmjs.org/", "componentMaxAgeMinutes": 1440, "metadataMaxAgeMinutes": 1440}, "negativeCache": {"enabled": true, "ttlMinutes": 1440}, "httpClient": {"blocked": false, "autoBlock": true}}
HTTP 201
[Captures]
n: jsonpath "$.name"

# Paquet à portée, comme npm (@types%2fms).
GET {{base}}/repository/{{n}}/@types%2fms
[BasicAuth]
{{utilisateur}}: {{mot_de_passe}}
[Options]
retry: 30
retry-interval: 300
HTTP 200
[Asserts]
jsonpath "$.name" == "@types/ms"
jsonpath "$.versions['0.7.34'].dist.tarball" contains "/repository/{{n}}/@types/ms/-/ms-0.7.34.tgz"
jsonpath "$.versions['0.7.34'].dist.tarball" not contains "registry.npmjs.org"

GET {{base}}/repository/{{n}}/@types/ms/-/ms-0.7.34.tgz
[BasicAuth]
{{utilisateur}}: {{mot_de_passe}}
HTTP 200
[Asserts]
bytes startsWith hex,1f8b;

# Paquet sans portée.
GET {{base}}/repository/{{n}}/ms
[BasicAuth]
{{utilisateur}}: {{mot_de_passe}}
HTTP 200
[Asserts]
jsonpath "$.name" == "ms"
jsonpath "$.versions['2.1.3'].dist.tarball" contains "/repository/{{n}}/ms/-/ms-2.1.3.tgz"

GET {{base}}/repository/{{n}}/ms/-/ms-2.1.3.tgz
[BasicAuth]
{{utilisateur}}: {{mot_de_passe}}
HTTP 200
[Asserts]
bytes startsWith hex,1f8b;

# Paquet inconnu du registre.
GET {{base}}/repository/{{n}}/@preuve-hangar-inexistant%2fpas-de-paquet
[BasicAuth]
{{utilisateur}}: {{mot_de_passe}}
HTTP 404

# Publication refusée.
PUT {{base}}/repository/{{n}}/@types%2fms
Content-Type: application/json
[BasicAuth]
{{utilisateur}}: {{mot_de_passe}}
{"name": "@types/ms", "versions": {}}
HTTP *
[Asserts]
status >= 400
status < 500

# D-023 : les archives mises en cache sont des composants de CONTENU (portée, nom, version).
GET {{base}}/api/v1/search/components?repository={{n}}
[Options]
retry: 20
retry-interval: 300
HTTP 200
[Asserts]
jsonpath "$.items[?(@.version == '0.7.34')].name" nth 0 == "ms"
jsonpath "$.items[?(@.version == '2.1.3')].name" nth 0 == "ms"

DELETE {{base}}/api/v1/repositories/{{n}}
X-XSRF-TOKEN: {{xsrf}}
HTTP 204
