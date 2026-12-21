# F-TRAITEMENTS-052 : les appels webhook partent par le pool d'envoi (nexus.webhook.pool.size, Hangar
# hangar.webhook.pool-size, défaut 128, RG-TRAITEMENTS-063) : avec la valeur par défaut de la pile, un appel refusé par son
# destinataire (récepteur de webhooks de la pile, D-027 : /echec/503/… répond 503) est un échec seulement journalisé,
# sans nouvel essai : un seul appel reçu, même après 8 s. Les réponses de l'API ne l'attendent pas (envoi asynchrone).
# La taille du pool elle-même (et le refus d'une taille nulle au démarrage) n'est pas observable par l'API : test serveur.
POST {{base}}/api/v1/session
{"username": "{{utilisateur}}", "password": "{{mot_de_passe}}"}
HTTP 200
[Captures]
xsrf: cookie "XSRF-TOKEN"

GET {{base}}/api/v1/capabilities
HTTP 200
[Asserts]
jsonpath "$.items[?(@.typeId == 'audit')].enabled" includes true

POST {{base}}/api/v1/capabilities
X-XSRF-TOKEN: {{xsrf}}
{"typeId": "webhook.global", "properties": {"names": ["audit"], "url": "http://recepteur-webhooks:8080/echec/503/f-traitements-052/{{newUuid}}"}}
HTTP 201
[Captures]
c: jsonpath "$.id"
chemin: jsonpath "$.properties.url" regex "^http://recepteur-webhooks:8080(/.*)$"

# X-002 : l'abonnement est vu par toutes les instances en 5 s au plus (D-009).
POST {{base}}/api/v1/log-levels
X-XSRF-TOKEN: {{xsrf}}
[Options]
delay: 6000
{"name": "com.example.p052-{{c}}", "level": "DEBUG"}
HTTP 200
[Asserts]
duration < 5000

GET {{webhooks}}/_appels?chemin={{chemin}}
[Options]
retry: 30
retry-interval: 300
HTTP 200
[Asserts]
jsonpath "$[?(@.json.audit.context == 'com.example.p052-{{c}}')]" count == 1
jsonpath "$[?(@.json.audit.context == 'com.example.p052-{{c}}')].methode" includes "POST"
jsonpath "$[?(@.json.audit.context == 'com.example.p052-{{c}}')].entetes['X-Hangar-Webhook-ID']" includes "rm:global:audit"

GET {{webhooks}}/_appels?chemin={{chemin}}
[Options]
delay: 8000
HTTP 200
[Asserts]
jsonpath "$[?(@.json.audit.context == 'com.example.p052-{{c}}')]" count == 1

DELETE {{base}}/api/v1/log-levels/com.example.p052-{{c}}
X-XSRF-TOKEN: {{xsrf}}
HTTP 204

DELETE {{base}}/api/v1/capabilities/{{c}}
X-XSRF-TOKEN: {{xsrf}}
HTTP 204
