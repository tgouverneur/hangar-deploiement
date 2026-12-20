# F-DEPOTS-016 : contrôle de l'adresse distante (SSRF) : l'adresse des métadonnées des nuages (169.254.169.254) est toujours
# refusée ; une adresse mal formée aussi. Réseaux privés permis par défaut (RG-SOCLE-109, comme l'origine).
POST {{base}}/api/v1/session
{"username": "{{utilisateur}}", "password": "{{mot_de_passe}}"}
HTTP 200
[Captures]
xsrf: cookie "XSRF-TOKEN"

POST {{base}}/api/v1/repositories
X-XSRF-TOKEN: {{xsrf}}
{"name": "preuve-{{newUuid}}", "format": "maven2", "kind": "proxy", "online": true, "storage": {"name": "default", "checkContentType": false}, "maven": {"versionPolicy": "RELEASE", "layoutPolicy": "PERMISSIVE", "contentDisposition": "INLINE"}, "proxy": {"remoteUrl": "http://169.254.169.254/latest/", "componentMaxAgeMinutes": -1, "metadataMaxAgeMinutes": 1440}, "negativeCache": {"enabled": true, "ttlMinutes": 10}, "httpClient": {"blocked": false, "autoBlock": true}}
HTTP 400
[Asserts]
jsonpath "$.errors[0].field" == "proxy.remoteUrl"
jsonpath "$.errors[0].code" == "depots.repository.remote-url.refused"

POST {{base}}/api/v1/repositories
X-XSRF-TOKEN: {{xsrf}}
{"name": "preuve-{{newUuid}}", "format": "maven2", "kind": "proxy", "online": true, "storage": {"name": "default", "checkContentType": false}, "maven": {"versionPolicy": "RELEASE", "layoutPolicy": "PERMISSIVE", "contentDisposition": "INLINE"}, "proxy": {"remoteUrl": "pas une adresse", "componentMaxAgeMinutes": -1, "metadataMaxAgeMinutes": 1440}, "negativeCache": {"enabled": true, "ttlMinutes": 10}, "httpClient": {"blocked": false, "autoBlock": true}}
HTTP 400
[Asserts]
jsonpath "$.errors[0].code" == "depots.repository.remote-url.invalid"
jsonpath "$.errors[0].message" == "This remote address is not valid."
