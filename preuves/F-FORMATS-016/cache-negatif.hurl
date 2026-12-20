# F-FORMATS-016 : cache négatif d'un proxy : un fichier absent du distant (Maven Central, D-003) répond 404 ; bloqué
# ensuite par un administrateur, le distant n'est plus demandé, mais l'absence retenue répond encore 404 sans le message
# du blocage (M26) ; après « Clear caches », l'absence est oubliée : la même requête rencontre le blocage (M26).
POST {{base}}/api/v1/session
{"username": "{{utilisateur}}", "password": "{{mot_de_passe}}"}
HTTP 200
[Captures]
xsrf: cookie "XSRF-TOKEN"

POST {{base}}/api/v1/repositories
X-XSRF-TOKEN: {{xsrf}}
{"name": "preuve-{{newUuid}}", "format": "raw", "kind": "proxy", "online": true, "storage": {"name": "default", "checkContentType": false}, "raw": {"contentDisposition": "INLINE"}, "proxy": {"remoteUrl": "https://repo1.maven.org/maven2/", "componentMaxAgeMinutes": 1440, "metadataMaxAgeMinutes": 1440}, "negativeCache": {"enabled": true, "ttlMinutes": 10}, "httpClient": {"blocked": false, "autoBlock": true}}
HTTP 201
[Captures]
n: jsonpath "$.name"

GET {{base}}/repository/{{n}}/com/example/absent-de-maven-central/preuve.txt
[BasicAuth]
{{utilisateur}}: {{mot_de_passe}}
[Options]
retry: 30
retry-interval: 300
HTTP 404
[Asserts]
body not contains "blocked"

PUT {{base}}/api/v1/repositories/{{n}}
X-XSRF-TOKEN: {{xsrf}}
{"name": "{{n}}", "format": "raw", "kind": "proxy", "online": true, "storage": {"name": "default", "checkContentType": false}, "raw": {"contentDisposition": "INLINE"}, "proxy": {"remoteUrl": "https://repo1.maven.org/maven2/", "componentMaxAgeMinutes": 1440, "metadataMaxAgeMinutes": 1440}, "negativeCache": {"enabled": true, "ttlMinutes": 10}, "httpClient": {"blocked": true, "autoBlock": true}}
HTTP 200

GET {{base}}/repository/{{n}}/com/example/absent-de-maven-central/preuve.txt
[BasicAuth]
{{utilisateur}}: {{mot_de_passe}}
HTTP 404
[Asserts]
body not contains "Remote blocked"

POST {{base}}/api/v1/repositories/{{n}}/clear-caches
X-XSRF-TOKEN: {{xsrf}}
HTTP 204

GET {{base}}/repository/{{n}}/com/example/absent-de-maven-central/preuve.txt
[BasicAuth]
{{utilisateur}}: {{mot_de_passe}}
[Options]
retry: 20
retry-interval: 300
HTTP 404
[Asserts]
body contains "Remote blocked by an administrator"

DELETE {{base}}/api/v1/repositories/{{n}}
X-XSRF-TOKEN: {{xsrf}}
HTTP 204
