# F-SOCLE-062 (RG-SOCLE-125) : tampon du calcul des sommes de contrôle : 32 768 octets par défaut sur chaque instance.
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
jsonpath "$['hangar-properties']['hangar.checksums.buffer-size']" == "32768"

GET {{base}}/api/v1/system-information/instances/{{i2}}
HTTP 200
[Asserts]
jsonpath "$['hangar-properties']['hangar.checksums.buffer-size']" == "32768"

DELETE {{base}}/api/v1/session
X-XSRF-TOKEN: {{xsrf}}
HTTP 204
