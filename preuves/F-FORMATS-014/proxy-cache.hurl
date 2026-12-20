# F-FORMATS-014 : un proxy maven2 de Maven Central (registre public, D-003) récupère un fichier absent du cache, le met en
# cache (composant visible dans la recherche, D-023) ; quand le distant est bloqué par un administrateur, la copie en
# cache est encore servie (200), un fichier jamais récupéré répond 404 M26 ; « Clear caches » (jeton d'invalidation)
# garde les fichiers : la copie reste servie tant que le distant est bloqué.
POST {{base}}/api/v1/session
{"username": "{{utilisateur}}", "password": "{{mot_de_passe}}"}
HTTP 200
[Captures]
xsrf: cookie "XSRF-TOKEN"

POST {{base}}/api/v1/repositories
X-XSRF-TOKEN: {{xsrf}}
{"name": "preuve-{{newUuid}}", "format": "maven2", "kind": "proxy", "online": true, "storage": {"name": "default", "checkContentType": false}, "maven": {"versionPolicy": "RELEASE", "layoutPolicy": "PERMISSIVE", "contentDisposition": "INLINE"}, "proxy": {"remoteUrl": "https://repo1.maven.org/maven2/", "componentMaxAgeMinutes": 1440, "metadataMaxAgeMinutes": 1440}, "negativeCache": {"enabled": true, "ttlMinutes": 10}, "httpClient": {"blocked": false, "autoBlock": true}}
HTTP 201
[Captures]
n: jsonpath "$.name"

GET {{base}}/repository/{{n}}/junit/junit/4.13.2/junit-4.13.2.pom
[BasicAuth]
{{utilisateur}}: {{mot_de_passe}}
[Options]
retry: 30
retry-interval: 300
HTTP 200
[Asserts]
body contains "<artifactId>junit</artifactId>"
header "ETag" exists

GET {{base}}/api/v1/search/components?repository={{n}}
[Options]
retry: 20
retry-interval: 300
HTTP 200
[Asserts]
jsonpath "$.items[*].name" contains "junit"

PUT {{base}}/api/v1/repositories/{{n}}
X-XSRF-TOKEN: {{xsrf}}
{"name": "{{n}}", "format": "maven2", "kind": "proxy", "online": true, "storage": {"name": "default", "checkContentType": false}, "maven": {"versionPolicy": "RELEASE", "layoutPolicy": "PERMISSIVE", "contentDisposition": "INLINE"}, "proxy": {"remoteUrl": "https://repo1.maven.org/maven2/", "componentMaxAgeMinutes": 1440, "metadataMaxAgeMinutes": 1440}, "negativeCache": {"enabled": true, "ttlMinutes": 10}, "httpClient": {"blocked": true, "autoBlock": true}}
HTTP 200

GET {{base}}/repository/{{n}}/junit/junit/4.13.2/junit-4.13.2.pom
[BasicAuth]
{{utilisateur}}: {{mot_de_passe}}
[Options]
retry: 20
retry-interval: 300
HTTP 200
[Asserts]
body contains "<artifactId>junit</artifactId>"

GET {{base}}/repository/{{n}}/junit/junit/4.13.1/junit-4.13.1.pom
[BasicAuth]
{{utilisateur}}: {{mot_de_passe}}
[Options]
retry: 20
retry-interval: 300
HTTP 404
[Asserts]
body contains "Remote blocked by an administrator"

POST {{base}}/api/v1/repositories/{{n}}/clear-caches
X-XSRF-TOKEN: {{xsrf}}
HTTP 204

GET {{base}}/repository/{{n}}/junit/junit/4.13.2/junit-4.13.2.pom
[BasicAuth]
{{utilisateur}}: {{mot_de_passe}}
HTTP 200
[Asserts]
body contains "<artifactId>junit</artifactId>"

DELETE {{base}}/api/v1/repositories/{{n}}
X-XSRF-TOKEN: {{xsrf}}
HTTP 204
