# F-DEPOTS-101 (RG-DEPOTS-097, RG-DEPOTS-098, RG-DEPOTS-102) : la requête d'un dépôt proxy vers son distant passe par le client
# sortant de Hangar et suit les réglages du HTTP sortant : avec un mandataire HTTP injoignable (adresse .invalid, RFC 2606), le
# distant n'est pas atteint ; l'hôte du distant ajouté aux hôtes exclus du mandataire, il l'est aussitôt. Le distant est un dépôt
# hosted de la pile elle-même, lu par le répartiteur (réseau interne). Les réglages sont remis à leur état d'avant.
# Vérification rattrapage A, DEPOTS (2026-12-20).
POST {{base}}/api/v1/session
{"username": "{{utilisateur}}", "password": "{{mot_de_passe}}"}
HTTP 200
[Captures]
xsrf: cookie "XSRF-TOKEN"

GET {{base}}/api/v1/outbound-http
HTTP 200
[Captures]
avant: body
[Asserts]
jsonpath "$.httpProxy.enabled" == false

POST {{base}}/api/v1/repositories
X-XSRF-TOKEN: {{xsrf}}
{"name": "preuve-cs-h-{{newUuid}}", "format": "raw", "kind": "hosted", "online": true, "storage": {"name": "default", "checkContentType": false}, "hosted": {"uploadPolicy": "ALLOW"}, "raw": {"contentDisposition": "INLINE"}}
HTTP 201
[Captures]
h: jsonpath "$.name"

PUT {{base}}/repository/{{h}}/a.txt
[BasicAuth]
{{utilisateur}}: {{mot_de_passe}}
```
contenu du distant
```
HTTP 201

POST {{base}}/api/v1/repositories
X-XSRF-TOKEN: {{xsrf}}
{"name": "preuve-cs-p-{{newUuid}}", "format": "raw", "kind": "proxy", "online": true, "storage": {"name": "default", "checkContentType": false}, "proxy": {"remoteUrl": "http://repartiteur:8080/repository/{{h}}/", "componentMaxAgeMinutes": 1440, "metadataMaxAgeMinutes": 1440}, "negativeCache": {"enabled": false, "ttlMinutes": 1440}, "httpClient": {"blocked": false, "autoBlock": false, "connection": {"userAgentSuffix": "preuve-suffixe", "retries": 0, "timeoutSeconds": 5, "circularRedirects": false, "cookies": false, "useTrustStore": false}, "authentication": {"type": "username", "username": "{{utilisateur}}", "password": "{{mot_de_passe}}"}}, "raw": {"contentDisposition": "INLINE"}}
HTTP 201
[Captures]
p: jsonpath "$.name"

PUT {{base}}/api/v1/outbound-http
X-XSRF-TOKEN: {{xsrf}}
{"userAgentSuffix": null, "timeoutSeconds": 5, "retries": 0, "useTrustStore": false, "httpProxy": {"enabled": true, "host": "mandataire.invalid", "port": 3128, "authentication": null}, "httpsProxy": {"enabled": false, "host": null, "port": null, "authentication": null}, "nonProxyHosts": []}
HTTP 200

GET {{base}}/repository/{{p}}/a.txt
[BasicAuth]
{{utilisateur}}: {{mot_de_passe}}
[Options]
delay: 6000
HTTP *
[Asserts]
status != 200
body not contains "contenu du distant"

PUT {{base}}/api/v1/outbound-http
X-XSRF-TOKEN: {{xsrf}}
{"userAgentSuffix": null, "timeoutSeconds": 5, "retries": 0, "useTrustStore": false, "httpProxy": {"enabled": true, "host": "mandataire.invalid", "port": 3128, "authentication": null}, "httpsProxy": {"enabled": false, "host": null, "port": null, "authentication": null}, "nonProxyHosts": ["repartiteur"]}
HTTP 200

GET {{base}}/repository/{{p}}/a.txt
[BasicAuth]
{{utilisateur}}: {{mot_de_passe}}
[Options]
delay: 6000
retry: 10
retry-interval: 1000
HTTP 200
[Asserts]
body contains "contenu du distant"

PUT {{base}}/api/v1/outbound-http
X-XSRF-TOKEN: {{xsrf}}
{"userAgentSuffix": null, "timeoutSeconds": null, "retries": null, "useTrustStore": false, "httpProxy": {"enabled": false, "host": null, "port": null, "authentication": null}, "httpsProxy": {"enabled": false, "host": null, "port": null, "authentication": null}, "nonProxyHosts": []}
HTTP 200

GET {{base}}/api/v1/outbound-http
HTTP 200
[Asserts]
body == {{avant}}

DELETE {{base}}/api/v1/repositories/{{p}}
X-XSRF-TOKEN: {{xsrf}}
HTTP 204

DELETE {{base}}/api/v1/repositories/{{h}}
X-XSRF-TOKEN: {{xsrf}}
HTTP 204
