# F-FORMATS-065 (RG-FORMATS-086, RG-FORMATS-110) : réglages de démarrage de la reconstruction des métadonnées
# maven (hangar.maven.metadata-rebuild.*), lus par les deux instances avec leurs défauts (section hangar-properties des
# informations système) : lots de 1 000 chemins, 1 fil, 60 s d'attente. La tâche qui s'en sert est prouvée par F-FORMATS-057.
# Vérification FORMATS (rattrapage F, 2026-12-22).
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
jsonpath "$['hangar-properties']['hangar.maven.metadata-rebuild.buffer-size']" == "1000"
jsonpath "$['hangar-properties']['hangar.maven.metadata-rebuild.threads']" == "1"
jsonpath "$['hangar-properties']['hangar.maven.metadata-rebuild.timeout']" == "60s"

GET {{base}}/api/v1/system-information/instances/{{i2}}
HTTP 200
[Asserts]
jsonpath "$['hangar-properties']['hangar.maven.metadata-rebuild.buffer-size']" == "1000"
jsonpath "$['hangar-properties']['hangar.maven.metadata-rebuild.threads']" == "1"
jsonpath "$['hangar-properties']['hangar.maven.metadata-rebuild.timeout']" == "60s"

DELETE {{base}}/api/v1/session
X-XSRF-TOKEN: {{xsrf}}
HTTP 204
