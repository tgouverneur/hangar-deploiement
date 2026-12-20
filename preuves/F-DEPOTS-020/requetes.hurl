# F-DEPOTS-020 : réglages des requêtes d'un proxy : suffixe d'agent, reprises, délai, redirections circulaires, cookies,
# magasin de confiance ; un nombre de reprises hors bornes est refusé.
POST {{base}}/api/v1/session
{"username": "{{utilisateur}}", "password": "{{mot_de_passe}}"}
HTTP 200
[Captures]
xsrf: cookie "XSRF-TOKEN"

POST {{base}}/api/v1/repositories
X-XSRF-TOKEN: {{xsrf}}
{"name": "preuve-{{newUuid}}", "format": "maven2", "kind": "proxy", "online": true, "storage": {"name": "default", "checkContentType": false}, "maven": {"versionPolicy": "RELEASE", "layoutPolicy": "PERMISSIVE", "contentDisposition": "INLINE"}, "proxy": {"remoteUrl": "https://repo1.maven.org/maven2/", "componentMaxAgeMinutes": -1, "metadataMaxAgeMinutes": 1440}, "negativeCache": {"enabled": true, "ttlMinutes": 10}, "httpClient": {"blocked": false, "autoBlock": true, "connection": {"userAgentSuffix": "preuve", "retries": 2, "timeoutSeconds": 20, "circularRedirects": false, "cookies": false, "useTrustStore": false}}}
HTTP 201
[Captures]
n: jsonpath "$.name"

GET {{base}}/api/v1/repositories/{{n}}
HTTP 200
[Asserts]
jsonpath "$.httpClient.connection.userAgentSuffix" == "preuve"
jsonpath "$.httpClient.connection.retries" == 2
jsonpath "$.httpClient.connection.timeoutSeconds" == 20

PUT {{base}}/api/v1/repositories/{{n}}
X-XSRF-TOKEN: {{xsrf}}
{"name": "{{n}}", "format": "maven2", "kind": "proxy", "online": true, "storage": {"name": "default", "checkContentType": false}, "maven": {"versionPolicy": "RELEASE", "layoutPolicy": "PERMISSIVE", "contentDisposition": "INLINE"}, "proxy": {"remoteUrl": "https://repo1.maven.org/maven2/", "componentMaxAgeMinutes": -1, "metadataMaxAgeMinutes": 1440}, "negativeCache": {"enabled": true, "ttlMinutes": 10}, "httpClient": {"blocked": false, "autoBlock": true, "connection": {"userAgentSuffix": "preuve", "retries": 99, "timeoutSeconds": 20, "circularRedirects": false, "cookies": false, "useTrustStore": false}}}
HTTP 400
[Asserts]
jsonpath "$.errors[0].field" == "httpClient.connection.retries"

DELETE {{base}}/api/v1/repositories/{{n}}
X-XSRF-TOKEN: {{xsrf}}
HTTP 204
