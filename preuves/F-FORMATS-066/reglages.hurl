# F-FORMATS-066 (RG-FORMATS-085, RG-FORMATS-087, RG-FORMATS-110) : réglages de démarrage des instantanés inutilisés
# (hangar.maven.unused-snapshots.batch-size) et de la publication des index maven (hangar.maven.index.*), lus par les deux
# instances avec leurs défauts (section hangar-properties des informations système) : lots de 100, pages de 1 000,
# détection des doublons BLOOM, 1 Go de mémoire, 10 Go de disque. La publication qui s'en sert est prouvée par
# F-FORMATS-030 et F-FORMATS-058. Vérification FORMATS (rattrapage F, 2026-12-22).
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
jsonpath "$['hangar-properties']['hangar.maven.unused-snapshots.batch-size']" == "100"
jsonpath "$['hangar-properties']['hangar.maven.index.page-size']" == "1000"
jsonpath "$['hangar-properties']['hangar.maven.index.duplicate-detection']" == "BLOOM"
jsonpath "$['hangar-properties']['hangar.maven.index.heap-max-gb']" == "1"
jsonpath "$['hangar-properties']['hangar.maven.index.disk-max-gb']" == "10"

GET {{base}}/api/v1/system-information/instances/{{i2}}
HTTP 200
[Asserts]
jsonpath "$['hangar-properties']['hangar.maven.unused-snapshots.batch-size']" == "100"
jsonpath "$['hangar-properties']['hangar.maven.index.page-size']" == "1000"
jsonpath "$['hangar-properties']['hangar.maven.index.duplicate-detection']" == "BLOOM"
jsonpath "$['hangar-properties']['hangar.maven.index.heap-max-gb']" == "1"
jsonpath "$['hangar-properties']['hangar.maven.index.disk-max-gb']" == "10"

DELETE {{base}}/api/v1/session
X-XSRF-TOKEN: {{xsrf}}
HTTP 204
