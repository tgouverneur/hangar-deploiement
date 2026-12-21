# F-CONTENU-078 : webhook de dépôt « component » (RG-CONTENU-114, RG-CONTENU-118), reçu par le récepteur de webhooks de la
# pile (D-027) : un composant envoyé dans le dépôt abonné → un appel CREATED (repositoryName, action, component : id,
# componentId, format, name, group, version ; en-tête X-Hangar-Webhook-ID rm:repository:component) ; le composant supprimé
# → un appel DELETED ; un envoi dans un autre dépôt, non abonné → aucun appel.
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

POST {{base}}/api/v1/repositories
X-XSRF-TOKEN: {{xsrf}}
{"name": "preuve-{{newUuid}}", "format": "raw", "kind": "hosted", "online": true, "storage": {"name": "default", "checkContentType": false}, "hosted": {"uploadPolicy": "ALLOW"}, "raw": {"contentDisposition": "INLINE"}}
HTTP 201
[Captures]
autre: jsonpath "$.name"

POST {{base}}/api/v1/capabilities
X-XSRF-TOKEN: {{xsrf}}
{"typeId": "webhook.repository", "properties": {"repository": "{{n}}", "names": ["component"], "url": "http://recepteur-webhooks:8080/f-contenu-078/{{n}}"}}
HTTP 201
[Captures]
c: jsonpath "$.id"

POST {{base}}/api/v1/components?repository={{autre}}
X-XSRF-TOKEN: {{xsrf}}
[Options]
# X-002 : l'abonnement est vu par l'autre instance en 5 s au plus (D-009).
delay: 6000
[MultipartFormData]
raw.directory: docs
raw.asset1: file,webhook.txt; text/plain
raw.asset1.filename: autre.txt
HTTP 201

POST {{base}}/api/v1/components?repository={{n}}
X-XSRF-TOKEN: {{xsrf}}
[MultipartFormData]
raw.directory: docs
raw.asset1: file,webhook.txt; text/plain
raw.asset1.filename: guide.txt
HTTP 201

GET {{webhooks}}/_appels?chemin=/f-contenu-078/{{n}}
[Options]
retry: 30
retry-interval: 300
HTTP 200
[Asserts]
jsonpath "$" count == 1
jsonpath "$[0].methode" == "POST"
jsonpath "$[0].json.repositoryName" == "{{n}}"
jsonpath "$[0].json.action" == "CREATED"
jsonpath "$[0].json.component.format" == "raw"
jsonpath "$[0].json.component.name" == "docs/guide.txt"
jsonpath "$[0].json.component.componentId" exists
jsonpath "$[0].json.component.id" exists
jsonpath "$[0].entetes['X-Hangar-Webhook-ID']" == "rm:repository:component"
[Captures]
cid: jsonpath "$[0].json.component.componentId"

DELETE {{base}}/api/v1/components/{{cid}}
X-XSRF-TOKEN: {{xsrf}}
HTTP 204

GET {{webhooks}}/_appels?chemin=/f-contenu-078/{{n}}
[Options]
retry: 30
retry-interval: 300
HTTP 200
[Asserts]
jsonpath "$" count == 2
jsonpath "$[1].json.action" == "DELETED"
jsonpath "$[1].json.component.componentId" == "{{cid}}"

# L'envoi dans le dépôt non abonné n'a rien appelé : aucun appel ne nomme l'autre dépôt.
GET {{webhooks}}/_appels?chemin=/f-contenu-078/{{n}}
HTTP 200
[Asserts]
body not contains "{{autre}}"

DELETE {{base}}/api/v1/capabilities/{{c}}
X-XSRF-TOKEN: {{xsrf}}
HTTP 204

DELETE {{base}}/api/v1/repositories/{{n}}
X-XSRF-TOKEN: {{xsrf}}
HTTP 204

DELETE {{base}}/api/v1/repositories/{{autre}}
X-XSRF-TOKEN: {{xsrf}}
HTTP 204
