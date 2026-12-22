# F-FORMATS-063 (RG-FORMATS-044, RG-FORMATS-046, RG-FORMATS-110) : réglages de démarrage des proxys. Les deux instances
# lisent hangar.proxy.cooperation.* (section hangar-properties des informations système) avec leurs défauts : coopération
# active, 0 s, 30 s, 100 fils par clé. hangar.proxy.url-escape-rules n'est pas donné : ses règles par défaut s'appliquent
# (« % » → %25, « : » → %3A, espace → %20), puis raw encode « ^ ». Distant = récepteur local (D-027), qui enregistre le
# chemin tel que le proxy raw l'a demandé. Vérification FORMATS (rattrapage F, 2026-12-22).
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
jsonpath "$['hangar-properties']['hangar.proxy.cooperation.enabled']" == "true"
jsonpath "$['hangar-properties']['hangar.proxy.cooperation.major-timeout']" == "0s"
jsonpath "$['hangar-properties']['hangar.proxy.cooperation.minor-timeout']" == "30s"
jsonpath "$['hangar-properties']['hangar.proxy.cooperation.threads-per-key']" exists
jsonpath "$['hangar-properties']['hangar.proxy.url-escape-rules']" not exists

GET {{base}}/api/v1/system-information/instances/{{i2}}
HTTP 200
[Asserts]
jsonpath "$['hangar-properties']['hangar.proxy.cooperation.enabled']" == "true"
jsonpath "$['hangar-properties']['hangar.proxy.cooperation.major-timeout']" == "0s"
jsonpath "$['hangar-properties']['hangar.proxy.cooperation.minor-timeout']" == "30s"
jsonpath "$['hangar-properties']['hangar.proxy.cooperation.threads-per-key']" exists
jsonpath "$['hangar-properties']['hangar.proxy.url-escape-rules']" not exists

POST {{base}}/api/v1/repositories
X-XSRF-TOKEN: {{xsrf}}
{"name": "preuve-esc-{{newUuid}}", "format": "raw", "kind": "proxy", "online": true, "storage": {"name": "default", "checkContentType": false}, "proxy": {"remoteUrl": "http://recepteur-webhooks:8080/f-formats-063/", "componentMaxAgeMinutes": 1440, "metadataMaxAgeMinutes": 1440}, "negativeCache": {"enabled": false, "ttlMinutes": 1440}, "httpClient": {"blocked": false, "autoBlock": false}, "raw": {"contentDisposition": "INLINE"}}
HTTP 201
[Captures]
n: jsonpath "$.name"

GET {{base}}/repository/{{n}}/{{n}}/a%3Ab%25c%20d%5Ee.txt
[BasicAuth]
{{utilisateur}}: {{mot_de_passe}}
[Options]
retry: 30
retry-interval: 300
HTTP *
[Asserts]
status < 500

GET {{webhooks}}/_appels?chemin=/f-formats-063/{{n}}/
[Options]
retry: 30
retry-interval: 300
HTTP 200
[Asserts]
jsonpath "$" count >= 1
jsonpath "$[0].methode" == "GET"
jsonpath "$[0].chemin" == "/f-formats-063/{{n}}/a%3Ab%25c%20d%5Ee.txt"

DELETE {{base}}/api/v1/repositories/{{n}}
X-XSRF-TOKEN: {{xsrf}}
HTTP 204

DELETE {{base}}/api/v1/session
X-XSRF-TOKEN: {{xsrf}}
HTTP 204
