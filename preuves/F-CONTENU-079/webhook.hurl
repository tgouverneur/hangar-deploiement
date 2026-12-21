# F-CONTENU-079 : webhook de dépôt « asset » (RG-CONTENU-115, RG-CONTENU-118), reçu par le récepteur de webhooks de la pile
# (D-027) : un fichier déposé par un client (curl sur raw) dans le dépôt abonné → un appel CREATED (repositoryName, action,
# asset : id, assetId, format, name ; en-tête X-Hangar-Webhook-ID rm:repository:asset) ; son téléchargement → un appel
# UPDATED ; sa suppression → un appel DELETED ; jamais d'appel « component » pour un abonnement « asset ».
POST {{base}}/api/v1/session
{"username": "{{utilisateur}}", "password": "{{mot_de_passe}}"}
HTTP 200
[Captures]
xsrf: cookie "XSRF-TOKEN"

POST {{base}}/api/v1/repositories
X-XSRF-TOKEN: {{xsrf}}
{"name": "preuve-{{newUuid}}", "format": "raw", "kind": "hosted", "online": true, "storage": {"name": "default", "checkContentType": false}, "hosted": {"uploadPolicy": "ALLOW"}, "raw": {"contentDisposition": "INLINE"}}
HTTP 201
[Captures]
n: jsonpath "$.name"

POST {{base}}/api/v1/capabilities
X-XSRF-TOKEN: {{xsrf}}
{"typeId": "webhook.repository", "properties": {"repository": "{{n}}", "names": ["asset"], "url": "http://recepteur-webhooks:8080/f-contenu-079/{{n}}"}}
HTTP 201
[Captures]
c: jsonpath "$.id"

PUT {{base}}/repository/{{n}}/docs/a.txt
Content-Type: text/plain
[BasicAuth]
{{utilisateur}}: {{mot_de_passe}}
[Options]
# X-002 : l'abonnement est vu par l'autre instance en 5 s au plus (D-009).
delay: 6000
retry: 30
retry-interval: 200
```
a
```
HTTP 201

GET {{webhooks}}/_appels?chemin=/f-contenu-079/{{n}}
[Options]
retry: 30
retry-interval: 300
HTTP 200
[Asserts]
jsonpath "$" count == 1
jsonpath "$[0].methode" == "POST"
jsonpath "$[0].entetes['X-Hangar-Webhook-ID']" == "rm:repository:asset"
jsonpath "$[0].json.repositoryName" == "{{n}}"
jsonpath "$[0].json.action" == "CREATED"
jsonpath "$[0].json.asset.format" == "raw"
jsonpath "$[0].json.asset.name" == "/docs/a.txt"
jsonpath "$[0].json.asset.id" exists
jsonpath "$[0].json.component" not exists
[Captures]
aid: jsonpath "$[0].json.asset.assetId"

GET {{base}}/repository/{{n}}/docs/a.txt
[BasicAuth]
{{utilisateur}}: {{mot_de_passe}}
HTTP 200

GET {{webhooks}}/_appels?chemin=/f-contenu-079/{{n}}
[Options]
retry: 30
retry-interval: 300
HTTP 200
[Asserts]
jsonpath "$" count == 2
jsonpath "$[1].json.action" == "UPDATED"
jsonpath "$[1].json.asset.assetId" == "{{aid}}"

DELETE {{base}}/api/v1/assets/{{aid}}
X-XSRF-TOKEN: {{xsrf}}
HTTP 204

GET {{webhooks}}/_appels?chemin=/f-contenu-079/{{n}}
[Options]
retry: 30
retry-interval: 300
HTTP 200
[Asserts]
jsonpath "$" count == 3
jsonpath "$[2].json.action" == "DELETED"
jsonpath "$[2].json.asset.assetId" == "{{aid}}"

DELETE {{base}}/api/v1/capabilities/{{c}}
X-XSRF-TOKEN: {{xsrf}}
HTTP 204

DELETE {{base}}/api/v1/repositories/{{n}}
X-XSRF-TOKEN: {{xsrf}}
HTTP 204
