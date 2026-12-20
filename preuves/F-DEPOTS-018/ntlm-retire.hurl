# F-DEPOTS-019, F-DEPOTS-018 (Q-DEPOTS-005, RG-DEPOTS-031, E-DEPOTS-012) : l'identification Windows NTLM est retirée : un proxy
# demandé avec le type « ntlm », ou avec les champs ntlmHost / ntlmDomain, est refusé (400 request.malformed) et rien n'est créé ;
# le type « username » reste, sans champ NTLM dans la réponse. Vérification rattrapage A, DEPOTS (2026-12-20).
POST {{base}}/api/v1/session
{"username": "{{utilisateur}}", "password": "{{mot_de_passe}}"}
HTTP 200
[Captures]
xsrf: cookie "XSRF-TOKEN"

POST {{base}}/api/v1/repositories
X-XSRF-TOKEN: {{xsrf}}
{"name": "preuve-sansnt-{{newUuid}}", "format": "maven2", "kind": "proxy", "online": true, "storage": {"name": "default", "checkContentType": false}, "maven": {"versionPolicy": "RELEASE", "layoutPolicy": "PERMISSIVE", "contentDisposition": "INLINE"}, "proxy": {"remoteUrl": "https://repo1.maven.org/maven2/", "componentMaxAgeMinutes": -1, "metadataMaxAgeMinutes": 1440}, "negativeCache": {"enabled": true, "ttlMinutes": 10}, "httpClient": {"blocked": false, "autoBlock": true, "authentication": {"type": "ntlm", "username": "lecteur", "password": "preuve-mdp-essai", "ntlmHost": "poste", "ntlmDomain": "EXEMPLE"}}}
HTTP 400
[Asserts]
jsonpath "$.code" == "request.malformed"

POST {{base}}/api/v1/repositories
X-XSRF-TOKEN: {{xsrf}}
{"name": "preuve-sansnt-{{newUuid}}", "format": "maven2", "kind": "proxy", "online": true, "storage": {"name": "default", "checkContentType": false}, "maven": {"versionPolicy": "RELEASE", "layoutPolicy": "PERMISSIVE", "contentDisposition": "INLINE"}, "proxy": {"remoteUrl": "https://repo1.maven.org/maven2/", "componentMaxAgeMinutes": -1, "metadataMaxAgeMinutes": 1440}, "negativeCache": {"enabled": true, "ttlMinutes": 10}, "httpClient": {"blocked": false, "autoBlock": true, "authentication": {"type": "username", "username": "lecteur", "password": "preuve-mdp-essai", "ntlmHost": "poste", "ntlmDomain": "EXEMPLE"}}}
HTTP 400
[Asserts]
jsonpath "$.code" == "request.malformed"

GET {{base}}/api/v1/repositories?q=preuve-sansnt-
HTTP 200
[Asserts]
body not contains "preuve-sansnt-"

POST {{base}}/api/v1/repositories
X-XSRF-TOKEN: {{xsrf}}
{"name": "preuve-sansnt-{{newUuid}}", "format": "maven2", "kind": "proxy", "online": true, "storage": {"name": "default", "checkContentType": false}, "maven": {"versionPolicy": "RELEASE", "layoutPolicy": "PERMISSIVE", "contentDisposition": "INLINE"}, "proxy": {"remoteUrl": "https://repo1.maven.org/maven2/", "componentMaxAgeMinutes": -1, "metadataMaxAgeMinutes": 1440}, "negativeCache": {"enabled": true, "ttlMinutes": 10}, "httpClient": {"blocked": false, "autoBlock": true, "authentication": {"type": "username", "username": "lecteur", "password": "preuve-mdp-essai"}}}
HTTP 201
[Captures]
n: jsonpath "$.name"
[Asserts]
body not contains "ntlmHost"
body not contains "ntlmDomain"
body not contains "\"ntlm\""
jsonpath "$.httpClient.authentication.type" == "username"

DELETE {{base}}/api/v1/repositories/{{n}}
X-XSRF-TOKEN: {{xsrf}}
HTTP 204
