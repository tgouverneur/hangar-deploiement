# F-DEPOTS-105 : API, réglages de tous les dépôts : chaque dépôt avec ses sections ; pour alice (sans droit
# d'administration des dépôts), liste vide : filtrée par repository-admin:…:read.
POST {{base}}/api/v1/session
{"username": "{{utilisateur}}", "password": "{{mot_de_passe}}"}
HTTP 200
[Captures]
xsrf: cookie "XSRF-TOKEN"

GET {{base}}/api/v1/repository-settings
HTTP 200
[Asserts]
jsonpath "$.items[?(@.name == 'demo-proxy')].proxy.remoteUrl" exists
jsonpath "$.items[*].name" contains "maven-public"

GET {{base}}/api/v1/repository-settings
[BasicAuth]
alice: demo-alice-2026
HTTP 200
[Asserts]
jsonpath "$.items" count == 0
