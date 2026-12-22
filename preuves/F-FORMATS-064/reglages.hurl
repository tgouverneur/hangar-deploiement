# F-FORMATS-064 (RG-FORMATS-110) : réglages de démarrage de la fusion des métadonnées d'un groupe maven
# (hangar.maven.group-cooperation.*), lus par les deux instances avec leurs défauts (section hangar-properties des
# informations système) : coopération active, 0 s, 30 s, 100 fils par clé. Leur effet (une seule fusion par chemin et par
# instance) est couvert par la fusion des métadonnées du groupe, F-FORMATS-034. Vérification FORMATS (rattrapage F, 2026-12-22).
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
jsonpath "$['hangar-properties']['hangar.maven.group-cooperation.enabled']" == "true"
jsonpath "$['hangar-properties']['hangar.maven.group-cooperation.major-timeout']" == "0s"
jsonpath "$['hangar-properties']['hangar.maven.group-cooperation.minor-timeout']" == "30s"
jsonpath "$['hangar-properties']['hangar.maven.group-cooperation.threads-per-key']" exists

GET {{base}}/api/v1/system-information/instances/{{i2}}
HTTP 200
[Asserts]
jsonpath "$['hangar-properties']['hangar.maven.group-cooperation.enabled']" == "true"
jsonpath "$['hangar-properties']['hangar.maven.group-cooperation.major-timeout']" == "0s"
jsonpath "$['hangar-properties']['hangar.maven.group-cooperation.minor-timeout']" == "30s"
jsonpath "$['hangar-properties']['hangar.maven.group-cooperation.threads-per-key']" exists

DELETE {{base}}/api/v1/session
X-XSRF-TOKEN: {{xsrf}}
HTTP 204
