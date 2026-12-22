# F-FORMATS-067 (RG-FORMATS-098, RG-FORMATS-099, RG-FORMATS-105, RG-FORMATS-110) : réglages de démarrage apt
# (hangar.apt.paging-size, hangar.apt.metadata.*), lus par les deux instances avec leurs défauts (section hangar-properties
# des informations système) : pages de 100, reconstruction différée de 2 s, coopération active, 0 s, 30 s, 100 fils par
# clé. La reconstruction qui s'en sert est prouvée par F-FORMATS-044 et le scénario X-002 formats-ra.py. Vérification
# FORMATS (rattrapage F, 2026-12-22).
# Le nom « …threads-per-key » contient « key » : sa valeur est masquée (RG-ADMIN-059) ; seule sa présence est contrôlée.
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
jsonpath "$['hangar-properties']['hangar.apt.paging-size']" == "100"
jsonpath "$['hangar-properties']['hangar.apt.metadata.debounce']" == "2s"
jsonpath "$['hangar-properties']['hangar.apt.metadata.cooperation.enabled']" == "true"
jsonpath "$['hangar-properties']['hangar.apt.metadata.cooperation.major-timeout']" == "0s"
jsonpath "$['hangar-properties']['hangar.apt.metadata.cooperation.minor-timeout']" == "30s"
jsonpath "$['hangar-properties']['hangar.apt.metadata.cooperation.threads-per-key']" exists

GET {{base}}/api/v1/system-information/instances/{{i2}}
HTTP 200
[Asserts]
jsonpath "$['hangar-properties']['hangar.apt.paging-size']" == "100"
jsonpath "$['hangar-properties']['hangar.apt.metadata.debounce']" == "2s"
jsonpath "$['hangar-properties']['hangar.apt.metadata.cooperation.enabled']" == "true"
jsonpath "$['hangar-properties']['hangar.apt.metadata.cooperation.major-timeout']" == "0s"
jsonpath "$['hangar-properties']['hangar.apt.metadata.cooperation.minor-timeout']" == "30s"
jsonpath "$['hangar-properties']['hangar.apt.metadata.cooperation.threads-per-key']" exists

DELETE {{base}}/api/v1/session
X-XSRF-TOKEN: {{xsrf}}
HTTP 204
