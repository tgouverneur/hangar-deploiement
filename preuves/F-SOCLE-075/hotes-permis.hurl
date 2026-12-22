# F-SOCLE-075 : liste des hôtes distants permis (RG-SOCLE-132, Q-SOCLE-003) : lecture ; proxy Helm hors liste refusé à
# l'enregistrement (400 value.host.not-permitted) ; ajout de l'hôte, puis création ; vu par les deux instances en 5 s
# (X-002, D-009 : deux lectures de suite, le répartiteur alterne) ; doublon 409 ; entrée par défaut non retirable ;
# retrait ; sortie d'un proxy vers un hôte hors liste en 502 (RG-FORMATS-043) ; ajout refusé sans le droit (403).
POST {{base}}/api/v1/session
{"username": "{{utilisateur}}", "password": "{{mot_de_passe}}"}
HTTP 200
[Captures]
xsrf: cookie "XSRF-TOKEN"

# Point de départ connu : l'hôte d'essai laissé par une passe interrompue sur une pile gardée est retiré (204), ou absent (404).
DELETE {{base}}/api/v1/remote-hosts/charts.verif-socle.example.org
X-XSRF-TOKEN: {{xsrf}}
HTTP *
[Asserts]
status toString matches "^(204|404)$"

# Le retrait est vu par l'autre instance en 5 s au plus (D-009) : lecture répétée.
GET {{base}}/api/v1/remote-hosts
[Options]
retry: 10
retry-interval: 1000
HTTP 200
[Asserts]
jsonpath "$[?(@.host == 'charts.helm.sh')].origin" includes "default"
jsonpath "$[?(@.host == 'repo1.maven.org')].origin" includes "default"
jsonpath "$[*].host" not includes "charts.verif-socle.example.org"

# Proxy Helm vers un domaine hors liste : refusé à l'enregistrement.
POST {{base}}/api/v1/repositories
X-XSRF-TOKEN: {{xsrf}}
{"name": "preuve-hp-{{newUuid}}", "format": "helm", "kind": "proxy", "online": true, "storage": {"name": "default", "checkContentType": false}, "proxy": {"remoteUrl": "https://charts.verif-socle.example.org/stable/", "componentMaxAgeMinutes": 1440, "metadataMaxAgeMinutes": 1440}, "negativeCache": {"enabled": true, "ttlMinutes": 1440}, "httpClient": {"blocked": false, "autoBlock": true}}
HTTP 400
[Asserts]
jsonpath "$.code" == "request.invalid"
jsonpath "$.errors[0].field" == "proxy.remoteUrl"
jsonpath "$.errors[0].code" == "value.host.not-permitted"
jsonpath "$.errors[0].message" == "Host charts.verif-socle.example.org is not in the list of permitted remote hosts."

# Saisie invalide.
POST {{base}}/api/v1/remote-hosts
X-XSRF-TOKEN: {{xsrf}}
{"host": "https://charts.verif-socle.example.org/"}
HTTP 400
[Asserts]
jsonpath "$.errors[0].field" == "host"
jsonpath "$.errors[0].code" == "socle.remote-host.invalid"

# Ajout par l'administrateur, puis la création passe.
POST {{base}}/api/v1/remote-hosts
X-XSRF-TOKEN: {{xsrf}}
{"host": "Charts.Verif-Socle.example.org"}
HTTP 201
[Asserts]
jsonpath "$.host" == "charts.verif-socle.example.org"
jsonpath "$.origin" == "added"
jsonpath "$.addedBy" == "{{utilisateur}}"

POST {{base}}/api/v1/remote-hosts
X-XSRF-TOKEN: {{xsrf}}
{"host": "charts.verif-socle.example.org"}
HTTP 409
[Asserts]
jsonpath "$.code" == "socle.remote-host.exists"

# Vu par les deux instances en 5 s au plus (deux lectures de suite : une par instance).
GET {{base}}/api/v1/remote-hosts
[Options]
delay: 5000
HTTP 200
[Asserts]
jsonpath "$[?(@.host == 'charts.verif-socle.example.org')].origin" includes "added"

GET {{base}}/api/v1/remote-hosts
HTTP 200
[Asserts]
jsonpath "$[?(@.host == 'charts.verif-socle.example.org')].origin" includes "added"

POST {{base}}/api/v1/repositories
X-XSRF-TOKEN: {{xsrf}}
{"name": "preuve-hp-{{newUuid}}", "format": "helm", "kind": "proxy", "online": true, "storage": {"name": "default", "checkContentType": false}, "proxy": {"remoteUrl": "https://charts.verif-socle.example.org/stable/", "componentMaxAgeMinutes": 1440, "metadataMaxAgeMinutes": 1440}, "negativeCache": {"enabled": true, "ttlMinutes": 1440}, "httpClient": {"blocked": false, "autoBlock": true}}
HTTP 201
[Captures]
helm: jsonpath "$.name"

DELETE {{base}}/api/v1/repositories/{{helm}}
X-XSRF-TOKEN: {{xsrf}}
HTTP 204

# Une entrée par défaut ne se retire pas ; l'entrée ajoutée se retire une fois.
DELETE {{base}}/api/v1/remote-hosts/charts.helm.sh
X-XSRF-TOKEN: {{xsrf}}
HTTP 409
[Asserts]
jsonpath "$.code" == "socle.remote-host.default"

DELETE {{base}}/api/v1/remote-hosts/charts.verif-socle.example.org
X-XSRF-TOKEN: {{xsrf}}
HTTP 204

DELETE {{base}}/api/v1/remote-hosts/charts.verif-socle.example.org
X-XSRF-TOKEN: {{xsrf}}
HTTP 404
[Asserts]
jsonpath "$.code" == "socle.remote-host.not-found"

GET {{base}}/api/v1/remote-hosts
[Options]
delay: 5000
HTTP 200
[Asserts]
jsonpath "$[*].host" not includes "charts.verif-socle.example.org"

# Sortie d'un proxy (raw) vers un hôte hors liste : 502, rien n'est contacté.
POST {{base}}/api/v1/repositories
X-XSRF-TOKEN: {{xsrf}}
{"name": "preuve-hp-{{newUuid}}", "format": "raw", "kind": "proxy", "online": true, "storage": {"name": "default", "checkContentType": false}, "proxy": {"remoteUrl": "https://files.verif-socle.example.org/", "componentMaxAgeMinutes": 1440, "metadataMaxAgeMinutes": 1440}, "negativeCache": {"enabled": false, "ttlMinutes": 1440}, "httpClient": {"blocked": false, "autoBlock": false}, "raw": {"contentDisposition": "ATTACHMENT"}}
HTTP 201
[Captures]
raw: jsonpath "$.name"

GET {{base}}/repository/{{raw}}/un/fichier.txt
[BasicAuth]
{{utilisateur}}: {{mot_de_passe}}
HTTP 502

DELETE {{base}}/api/v1/repositories/{{raw}}
X-XSRF-TOKEN: {{xsrf}}
HTTP 204

# Sans le droit d'ajouter un dépôt helm (alice, demo-dev) : ajout refusé, liste non modifiée.
POST {{base}}/api/v1/session
{"username": "alice", "password": "demo-alice-2026"}
HTTP 200
[Asserts]
jsonpath "$.userId" == "alice"

POST {{base}}/api/v1/remote-hosts
X-XSRF-TOKEN: {{xsrf}}
{"host": "charts.verif-socle.example.org"}
HTTP 403
[Asserts]
jsonpath "$.code" == "auth.forbidden"
