# F-DEPOTS-126 : webhook global « repository » (RG-DEPOTS-120), reçu par le récepteur de webhooks de la pile (D-027) :
# un dépôt créé, modifié (mis hors service), supprimé → trois appels CREATED, UPDATED, DELETED, un seul chacun dans la
# grappe (X-002), avec repository (format, name, type), nodeId, timestamp, initiator ; en-tête X-Hangar-Webhook-ID
# rm:global:repository. Webhook global coupé → plus aucun appel. D'autres preuves peuvent créer des dépôts en même temps :
# seuls les appels qui nomment le dépôt de la preuve sont comptés.
POST {{base}}/api/v1/session
{"username": "{{utilisateur}}", "password": "{{mot_de_passe}}"}
HTTP 200
[Captures]
xsrf: cookie "XSRF-TOKEN"

POST {{base}}/api/v1/capabilities
X-XSRF-TOKEN: {{xsrf}}
{"typeId": "webhook.global", "notes": "Proof F-DEPOTS-126", "properties": {"names": ["repository"], "url": "http://recepteur-webhooks:8080/f-depots-126/{{newUuid}}"}}
HTTP 201
[Captures]
c: jsonpath "$.id"
url: jsonpath "$.properties.url"
chemin: jsonpath "$.properties.url" regex "^http://recepteur-webhooks:8080(/f-depots-126/.+)$"
[Asserts]
jsonpath "$.summary" == "repository"

POST {{base}}/api/v1/repositories
X-XSRF-TOKEN: {{xsrf}}
{"name": "preuve-wh-{{newUuid}}", "format": "raw", "kind": "hosted", "online": true, "storage": {"name": "default", "checkContentType": false}, "hosted": {"uploadPolicy": "ALLOW"}, "raw": {"contentDisposition": "INLINE"}}
HTTP 201
[Captures]
n: jsonpath "$.name"

GET {{webhooks}}/_appels?chemin={{chemin}}
[Options]
retry: 30
retry-interval: 300
HTTP 200
[Asserts]
jsonpath "$[?(@.json.repository.name == '{{n}}')]" count == 1
jsonpath "$[?(@.json.repository.name == '{{n}}')].methode" nth 0 == "POST"
jsonpath "$[?(@.json.repository.name == '{{n}}')].json.action" nth 0 == "CREATED"
jsonpath "$[?(@.json.repository.name == '{{n}}')].json.repository.format" nth 0 == "raw"
jsonpath "$[?(@.json.repository.name == '{{n}}')].json.repository.type" nth 0 == "hosted"
jsonpath "$[?(@.json.repository.name == '{{n}}')].json.nodeId" nth 0 matches "^.+$"
jsonpath "$[?(@.json.repository.name == '{{n}}')].json.timestamp" nth 0 matches "^\\d{4}-\\d{2}-\\d{2}T\\d{2}:\\d{2}(:\\d{2})?Z$"
jsonpath "$[?(@.json.repository.name == '{{n}}')].json.initiator" nth 0 startsWith "{{utilisateur}}/"
jsonpath "$[?(@.json.repository.name == '{{n}}')].entetes['X-Hangar-Webhook-ID']" nth 0 == "rm:global:repository"
# RG-DEPOTS-098 (« autres services », rattrapage F) : envoyé par le client sortant commun, avec l'agent Hangar (RG-DEPOTS-103).
jsonpath "$[?(@.json.repository.name == '{{n}}')].entetes['User-Agent']" nth 0 matches "^Hangar/[^ ]+ \\([^;]+; [^;]+; [^;]+; [^)]+\\)"
jsonpath "$[?(@.json.repository.name == '{{n}}')].entetes['User-Agent']" nth 0 not contains "Java-http-client"

PUT {{base}}/api/v1/repositories/{{n}}
X-XSRF-TOKEN: {{xsrf}}
{"name": "{{n}}", "format": "raw", "kind": "hosted", "online": false, "storage": {"name": "default", "checkContentType": false}, "hosted": {"uploadPolicy": "ALLOW"}, "raw": {"contentDisposition": "INLINE"}}
HTTP 200

GET {{webhooks}}/_appels?chemin={{chemin}}
[Options]
retry: 30
retry-interval: 300
HTTP 200
[Asserts]
jsonpath "$[?(@.json.repository.name == '{{n}}')]" count == 2
jsonpath "$[?(@.json.repository.name == '{{n}}')].json.action" nth 1 == "UPDATED"

DELETE {{base}}/api/v1/repositories/{{n}}
X-XSRF-TOKEN: {{xsrf}}
HTTP 204

GET {{webhooks}}/_appels?chemin={{chemin}}
[Options]
retry: 30
retry-interval: 300
HTTP 200
[Asserts]
jsonpath "$[?(@.json.repository.name == '{{n}}')]" count == 3
jsonpath "$[?(@.json.repository.name == '{{n}}')].json.action" nth 2 == "DELETED"
jsonpath "$[?(@.json.repository.name == '{{n}}')].json.repository.name" nth 2 == "{{n}}"

# Webhook global coupé : un dépôt créé puis supprimé n'appelle plus rien.
PUT {{base}}/api/v1/capabilities/{{c}}
X-XSRF-TOKEN: {{xsrf}}
{"enabled": false, "notes": "Proof F-DEPOTS-126", "properties": {"names": ["repository"], "url": "{{url}}"}}
HTTP 200

POST {{base}}/api/v1/repositories
X-XSRF-TOKEN: {{xsrf}}
[Options]
# X-002 : la capacité coupée est vue par l'autre instance en 5 s au plus (D-009).
delay: 6000
{"name": "preuve-wh-off-{{newUuid}}", "format": "raw", "kind": "hosted", "online": true, "storage": {"name": "default", "checkContentType": false}, "hosted": {"uploadPolicy": "ALLOW"}, "raw": {"contentDisposition": "INLINE"}}
HTTP 201
[Captures]
off: jsonpath "$.name"

DELETE {{base}}/api/v1/repositories/{{off}}
X-XSRF-TOKEN: {{xsrf}}
HTTP 204

GET {{webhooks}}/_appels?chemin={{chemin}}
[Options]
delay: 2000
HTTP 200
[Asserts]
body not contains "{{off}}"

DELETE {{base}}/api/v1/capabilities/{{c}}
X-XSRF-TOKEN: {{xsrf}}
HTTP 204
