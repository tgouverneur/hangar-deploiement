# F-COQUILLE-055 : contrôle commun d'adresse web côté serveur (RG-COQUILLE-094 ; C49, C61, C67 ; E-COQUILLE-019, Q-TRV-004) :
# adresse distante d'un dépôt proxy avec un blanc final, en ftp, port 0 ou 65536 → 400 value.url.invalid « Enter a web address
# such as https://repo.example.org » sur proxy.remoteUrl, rien créé ; IPv6 entre crochets et nom avec « _ » acceptés. Même refus pour le champ URL d'une capacité.
POST {{base}}/api/v1/session
{"username": "{{utilisateur}}", "password": "{{mot_de_passe}}"}
HTTP 200
[Captures]
xsrf: cookie "XSRF-TOKEN"

POST {{base}}/api/v1/repositories
X-XSRF-TOKEN: {{xsrf}}
{"name": "preuve-url-{{newUuid}}", "format": "maven2", "kind": "proxy", "online": true, "storage": {"name": "default", "checkContentType": false}, "maven": {"versionPolicy": "RELEASE", "layoutPolicy": "PERMISSIVE", "contentDisposition": "INLINE"}, "negativeCache": {"enabled": true, "ttlMinutes": 10}, "httpClient": {"blocked": false, "autoBlock": true}, "proxy": {"remoteUrl": "https://repo.example.org/x ", "componentMaxAgeMinutes": -1, "metadataMaxAgeMinutes": 1440}}
HTTP 400
[Asserts]
jsonpath "$.errors[?(@.field == 'proxy.remoteUrl')].code" contains "value.url.invalid"
jsonpath "$.errors[?(@.field == 'proxy.remoteUrl')].message" contains "Enter a web address such as https://repo.example.org"

POST {{base}}/api/v1/repositories
X-XSRF-TOKEN: {{xsrf}}
{"name": "preuve-url-{{newUuid}}", "format": "maven2", "kind": "proxy", "online": true, "storage": {"name": "default", "checkContentType": false}, "maven": {"versionPolicy": "RELEASE", "layoutPolicy": "PERMISSIVE", "contentDisposition": "INLINE"}, "negativeCache": {"enabled": true, "ttlMinutes": 10}, "httpClient": {"blocked": false, "autoBlock": true}, "proxy": {"remoteUrl": "ftp://repo.example.org", "componentMaxAgeMinutes": -1, "metadataMaxAgeMinutes": 1440}}
HTTP 400
[Asserts]
jsonpath "$.errors[?(@.field == 'proxy.remoteUrl')].code" contains "value.url.invalid"
jsonpath "$.errors[?(@.field == 'proxy.remoteUrl')].message" contains "Enter a web address such as https://repo.example.org"

POST {{base}}/api/v1/repositories
X-XSRF-TOKEN: {{xsrf}}
{"name": "preuve-url-{{newUuid}}", "format": "maven2", "kind": "proxy", "online": true, "storage": {"name": "default", "checkContentType": false}, "maven": {"versionPolicy": "RELEASE", "layoutPolicy": "PERMISSIVE", "contentDisposition": "INLINE"}, "negativeCache": {"enabled": true, "ttlMinutes": 10}, "httpClient": {"blocked": false, "autoBlock": true}, "proxy": {"remoteUrl": "http://repo.example.org:0", "componentMaxAgeMinutes": -1, "metadataMaxAgeMinutes": 1440}}
HTTP 400
[Asserts]
jsonpath "$.errors[?(@.field == 'proxy.remoteUrl')].code" contains "value.url.invalid"
jsonpath "$.errors[?(@.field == 'proxy.remoteUrl')].message" contains "Enter a web address such as https://repo.example.org"

POST {{base}}/api/v1/repositories
X-XSRF-TOKEN: {{xsrf}}
{"name": "preuve-url-{{newUuid}}", "format": "maven2", "kind": "proxy", "online": true, "storage": {"name": "default", "checkContentType": false}, "maven": {"versionPolicy": "RELEASE", "layoutPolicy": "PERMISSIVE", "contentDisposition": "INLINE"}, "negativeCache": {"enabled": true, "ttlMinutes": 10}, "httpClient": {"blocked": false, "autoBlock": true}, "proxy": {"remoteUrl": "https://repo.example.org:65536", "componentMaxAgeMinutes": -1, "metadataMaxAgeMinutes": 1440}}
HTTP 400
[Asserts]
jsonpath "$.errors[?(@.field == 'proxy.remoteUrl')].code" contains "value.url.invalid"
jsonpath "$.errors[?(@.field == 'proxy.remoteUrl')].message" contains "Enter a web address such as https://repo.example.org"

POST {{base}}/api/v1/repositories
X-XSRF-TOKEN: {{xsrf}}
{"name": "preuve-url-{{newUuid}}", "format": "maven2", "kind": "proxy", "online": true, "storage": {"name": "default", "checkContentType": false}, "maven": {"versionPolicy": "RELEASE", "layoutPolicy": "PERMISSIVE", "contentDisposition": "INLINE"}, "negativeCache": {"enabled": true, "ttlMinutes": 10}, "httpClient": {"blocked": false, "autoBlock": true}, "proxy": {"remoteUrl": "http://[2001:db8::1]:8081/repo", "componentMaxAgeMinutes": -1, "metadataMaxAgeMinutes": 1440}}
HTTP 201
[Captures]
n: jsonpath "$.name"
[Asserts]
jsonpath "$.proxy.remoteUrl" startsWith "http://[2001:db8::1]:8081/repo"

DELETE {{base}}/api/v1/repositories/{{n}}
X-XSRF-TOKEN: {{xsrf}}
HTTP 204

POST {{base}}/api/v1/repositories
X-XSRF-TOKEN: {{xsrf}}
{"name": "preuve-url-{{newUuid}}", "format": "maven2", "kind": "proxy", "online": true, "storage": {"name": "default", "checkContentType": false}, "maven": {"versionPolicy": "RELEASE", "layoutPolicy": "PERMISSIVE", "contentDisposition": "INLINE"}, "negativeCache": {"enabled": true, "ttlMinutes": 10}, "httpClient": {"blocked": false, "autoBlock": true}, "proxy": {"remoteUrl": "https://my_repo.example.org/", "componentMaxAgeMinutes": -1, "metadataMaxAgeMinutes": 1440}}
HTTP 201
[Captures]
n: jsonpath "$.name"
[Asserts]
jsonpath "$.proxy.remoteUrl" startsWith "https://my_repo.example.org/"

DELETE {{base}}/api/v1/repositories/{{n}}
X-XSRF-TOKEN: {{xsrf}}
HTTP 204

GET {{base}}/api/v1/repositories?q=preuve-url-
HTTP 200
[Asserts]
body not contains "preuve-url-"

# Même contrôle sur le champ URL d'une capacité (C67) : blanc final refusé.
POST {{base}}/api/v1/capabilities
X-XSRF-TOKEN: {{xsrf}}
{"typeId": "webhook.global", "notes": null, "properties": {"names": "audit", "url": "http://recepteur-webhooks:8080/x "}}
HTTP 400
[Asserts]
jsonpath "$.errors[?(@.field == 'properties.url')].code" contains "value.url.invalid"
