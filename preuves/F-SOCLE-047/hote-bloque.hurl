# F-SOCLE-047 : contrôle des adresses distantes (SSRF) à l'enregistrement d'un dépôt proxy : un hôte résolu en
# 169.254.169.254 est toujours refusé (RG-SOCLE-106, « blocked address ») ; un hôte public est accepté (RG-SOCLE-109 :
# réseaux privés permis par défaut, seule l'adresse des métadonnées est bloquée). Le dépôt accepté est supprimé.
POST {{base}}/api/v1/session
{"username": "{{utilisateur}}", "password": "{{mot_de_passe}}"}
HTTP 200
[Captures]
xsrf: cookie "XSRF-TOKEN"

POST {{base}}/api/v1/repositories
X-XSRF-TOKEN: {{xsrf}}
{"name": "preuve-ssrf-{{newUuid}}", "format": "raw", "kind": "proxy", "online": true, "storage": {"name": "default", "checkContentType": false}, "raw": {"contentDisposition": "ATTACHMENT"}, "proxy": {"remoteUrl": "http://169.254.169.254/latest/", "componentMaxAgeMinutes": 1440, "metadataMaxAgeMinutes": 1440}, "negativeCache": {"enabled": true, "ttlMinutes": 10}, "httpClient": {"blocked": false, "autoBlock": true}}
HTTP 400
[Asserts]
jsonpath "$.errors[?(@.field == 'proxy.remoteUrl')].code" includes "depots.repository.remote-url.refused"
jsonpath "$.errors[?(@.field == 'proxy.remoteUrl')].message" nth 0 contains "169.254.169.254 (blocked address)"

POST {{base}}/api/v1/repositories
X-XSRF-TOKEN: {{xsrf}}
{"name": "preuve-ssrf-ok-{{newUuid}}", "format": "raw", "kind": "proxy", "online": false, "storage": {"name": "default", "checkContentType": false}, "raw": {"contentDisposition": "ATTACHMENT"}, "proxy": {"remoteUrl": "https://repo.example.org/raw/", "componentMaxAgeMinutes": 1440, "metadataMaxAgeMinutes": 1440}, "negativeCache": {"enabled": true, "ttlMinutes": 10}, "httpClient": {"blocked": false, "autoBlock": true}}
HTTP 201
[Captures]
nom: jsonpath "$.name"

DELETE {{base}}/api/v1/repositories/{{nom}}
X-XSRF-TOKEN: {{xsrf}}
HTTP 204

DELETE {{base}}/api/v1/session
X-XSRF-TOKEN: {{xsrf}}
HTTP 204
