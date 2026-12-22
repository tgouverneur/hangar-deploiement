# F-SOCLE-051 (RG-SOCLE-110) : cache du contrôle des hôtes : 1 000 hôtes, gardés 10 min, sur chaque instance.
# Vérification SOCLE (rattrapage F, 2026-12-22).
POST {{base}}/api/v1/session
{"username": "{{utilisateur}}", "password": "{{mot_de_passe}}"}
HTTP 200
[Captures]
xsrf: cookie "XSRF-TOKEN"

GET {{base}}/api/v1/system-information/instances
HTTP 200
[Captures]
i1: jsonpath "$.items[0].id"
i2: jsonpath "$.items[1].id"
[Asserts]
jsonpath "$.items" count == 2

GET {{base}}/api/v1/system-information/instances/{{i1}}
HTTP 200
[Asserts]
jsonpath "$['hangar-properties']['hangar.proxy.private-networks.cache-size']" == "1000"
jsonpath "$['hangar-properties']['hangar.proxy.private-networks.cache-expiration']" == "10m"

GET {{base}}/api/v1/system-information/instances/{{i2}}
HTTP 200
[Asserts]
jsonpath "$['hangar-properties']['hangar.proxy.private-networks.cache-size']" == "1000"
jsonpath "$['hangar-properties']['hangar.proxy.private-networks.cache-expiration']" == "10m"

DELETE {{base}}/api/v1/session
X-XSRF-TOKEN: {{xsrf}}
HTTP 204
