# F-FORMATS-032 : agent utilisateur d'un proxy maven (RG-FORMATS-073 origine, RG-FORMATS-074 et E-FORMATS-003 Hangar) :
# Hangar envoie à un distant maven le même agent qu'aux autres distants (« Hangar/<version> (<système>) » suivi des
# suffixes), sans marqueur d'analyse d'usage ni nom de produit de l'origine. Distant = récepteur local (D-027), qui
# enregistre les en-têtes de la requête du proxy ; le suffixe du dépôt est ajouté en dernier.
POST {{base}}/api/v1/session
{"username": "{{utilisateur}}", "password": "{{mot_de_passe}}"}
HTTP 200
[Captures]
xsrf: cookie "XSRF-TOKEN"

POST {{base}}/api/v1/repositories
X-XSRF-TOKEN: {{xsrf}}
{"name": "preuve-ua-{{newUuid}}", "format": "maven2", "kind": "proxy", "online": true, "storage": {"name": "default", "checkContentType": false}, "maven": {"versionPolicy": "RELEASE", "layoutPolicy": "PERMISSIVE", "contentDisposition": "INLINE"}, "proxy": {"remoteUrl": "http://recepteur-webhooks:8080/f-formats-032/", "componentMaxAgeMinutes": 1440, "metadataMaxAgeMinutes": 1440}, "negativeCache": {"enabled": false, "ttlMinutes": 1440}, "httpClient": {"blocked": false, "autoBlock": false, "connection": {"userAgentSuffix": "suffixe-preuve-032", "retries": 0, "timeoutSeconds": 10, "circularRedirects": false, "cookies": false, "useTrustStore": false}}}
HTTP 201
[Captures]
n: jsonpath "$.name"

GET {{base}}/repository/{{n}}/com/example/{{n}}/1.0/{{n}}-1.0.pom
[BasicAuth]
{{utilisateur}}: {{mot_de_passe}}
[Options]
retry: 30
retry-interval: 300
HTTP *
[Asserts]
status < 500

GET {{webhooks}}/_appels?chemin=/f-formats-032/com/example/{{n}}/
[Options]
retry: 30
retry-interval: 300
HTTP 200
[Asserts]
jsonpath "$" count >= 1
jsonpath "$[0].methode" == "GET"
jsonpath "$[0].chemin" == "/f-formats-032/com/example/{{n}}/1.0/{{n}}-1.0.pom"
jsonpath "$[0].entetes['User-Agent']" startsWith "Hangar/"
jsonpath "$[0].entetes['User-Agent']" endsWith " suffixe-preuve-032"
jsonpath "$[0].entetes['User-Agent']" not contains "Nexus"
jsonpath "$[0].entetes['User-Agent']" not contains "Sonatype"
jsonpath "$[0].entetes['User-Agent']" not contains "nalytics"

DELETE {{base}}/api/v1/repositories/{{n}}
X-XSRF-TOKEN: {{xsrf}}
HTTP 204
