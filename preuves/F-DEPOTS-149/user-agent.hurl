# F-DEPOTS-149 (RG-DEPOTS-103, E-DEPOTS-007) : une requête sortante d'un dépôt proxy porte l'en-tête
# « Hangar/<version> (<os.name>; <os.version>; <os.arch>; <java.version>) » suivi du suffixe du dépôt, sans « Nexus ». Le distant
# est un dépôt hosted de la pile, lu directement sur l'instance backend-1 : son journal des requêtes (écran Logs) montre l'en-tête
# reçu. Vérification rattrapage A, DEPOTS (2026-12-20).
POST {{base}}/api/v1/session
{"username": "{{utilisateur}}", "password": "{{mot_de_passe}}"}
HTTP 200
[Captures]
xsrf: cookie "XSRF-TOKEN"

POST {{base}}/api/v1/repositories
X-XSRF-TOKEN: {{xsrf}}
{"name": "preuve-ua-h-{{newUuid}}", "format": "raw", "kind": "hosted", "online": true, "storage": {"name": "default", "checkContentType": false}, "hosted": {"uploadPolicy": "ALLOW"}, "raw": {"contentDisposition": "INLINE"}}
HTTP 201
[Captures]
h: jsonpath "$.name"

PUT {{base}}/repository/{{h}}/ua.txt
[BasicAuth]
{{utilisateur}}: {{mot_de_passe}}
```
agent
```
HTTP 201

POST {{base}}/api/v1/repositories
X-XSRF-TOKEN: {{xsrf}}
{"name": "preuve-ua-p-{{newUuid}}", "format": "raw", "kind": "proxy", "online": true, "storage": {"name": "default", "checkContentType": false}, "proxy": {"remoteUrl": "http://backend-1:8080/repository/{{h}}/", "componentMaxAgeMinutes": 1440, "metadataMaxAgeMinutes": 1440}, "negativeCache": {"enabled": false, "ttlMinutes": 1440}, "httpClient": {"blocked": false, "autoBlock": false, "connection": {"userAgentSuffix": "suffixe-{{h}}", "retries": 0, "timeoutSeconds": 10, "circularRedirects": false, "cookies": false, "useTrustStore": false}, "authentication": {"type": "username", "username": "{{utilisateur}}", "password": "{{mot_de_passe}}"}}, "raw": {"contentDisposition": "INLINE"}}
HTTP 201
[Captures]
p: jsonpath "$.name"

GET {{base}}/repository/{{p}}/ua.txt
[BasicAuth]
{{utilisateur}}: {{mot_de_passe}}
HTTP 200
[Asserts]
body contains "agent"

GET {{base}}/api/v1/logs/instances
HTTP 200
[Captures]
b1: jsonpath "$.items[?(@.name == 'backend-1')].id" nth 0

GET {{base}}/api/v1/logs/instances/{{b1}}/files/content?name=request.log&last=25600
HTTP 200
[Asserts]
body contains "/repository/{{h}}/ua.txt"
body matches /"Hangar\/[^" ]+ \([^;"]+; [^;"]+; [^;"]+; [^)"]+\) suffixe-preuve-ua-h-[0-9a-f-]+"/
body contains "suffixe-{{h}}\""
body not contains "Nexus/"

DELETE {{base}}/api/v1/repositories/{{p}}
X-XSRF-TOKEN: {{xsrf}}
HTTP 204

DELETE {{base}}/api/v1/repositories/{{h}}
X-XSRF-TOKEN: {{xsrf}}
HTTP 204
