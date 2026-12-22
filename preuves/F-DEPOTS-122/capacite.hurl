# F-DEPOTS-122 (RG-DEPOTS-116) : capacité « Download date » (« Storage Settings » de l'origine) : intervalle obligatoire, au
# moins 1 heure ; enregistrée avec 1, résumé « Every 1 hours » ; la date de dernier téléchargement d'un fichier n'est remise à
# jour que si la précédente est plus ancienne que l'intervalle : deux téléchargements à 3 s d'écart, par le répartiteur
# (donc par l'une ou l'autre instance), gardent la première date. Vérification DEPOTS (rattrapage F, 2026-12-22).
POST {{base}}/api/v1/session
{"username": "{{utilisateur}}", "password": "{{mot_de_passe}}"}
HTTP 200
[Captures]
xsrf: cookie "XSRF-TOKEN"

POST {{base}}/api/v1/capabilities
X-XSRF-TOKEN: {{xsrf}}
{"typeId": "storage.settings", "notes": "Proof F-DEPOTS-122", "properties": {"lastDownloadedIntervalHours": "0"}}
HTTP 400

POST {{base}}/api/v1/capabilities
X-XSRF-TOKEN: {{xsrf}}
{"typeId": "storage.settings", "notes": "Proof F-DEPOTS-122", "properties": {}}
HTTP 400

POST {{base}}/api/v1/capabilities
X-XSRF-TOKEN: {{xsrf}}
{"typeId": "storage.settings", "notes": "Proof F-DEPOTS-122", "properties": {"lastDownloadedIntervalHours": "1"}}
HTTP 201
[Captures]
c: jsonpath "$.id"
[Asserts]
jsonpath "$.summary" == "Every 1 hours"

POST {{base}}/api/v1/repositories
X-XSRF-TOKEN: {{xsrf}}
{"name": "preuve-dl-{{newUuid}}", "format": "raw", "kind": "hosted", "online": true, "storage": {"name": "default", "checkContentType": false}, "hosted": {"uploadPolicy": "ALLOW"}, "raw": {"contentDisposition": "INLINE"}}
HTTP 201
[Captures]
n: jsonpath "$.name"

PUT {{base}}/repository/{{n}}/a.txt
Content-Type: text/plain
[BasicAuth]
{{utilisateur}}: {{mot_de_passe}}
[Options]
retry: 30
retry-interval: 200
```
un
```
HTTP 201

GET {{base}}/api/v1/search/assets?repository={{n}}
HTTP 200
[Captures]
a: jsonpath "$.items[0].id"
[Asserts]
jsonpath "$.items[0].lastDownloaded" == null

GET {{base}}/repository/{{n}}/a.txt
[BasicAuth]
{{utilisateur}}: {{mot_de_passe}}
HTTP 200

GET {{base}}/api/v1/assets/{{a}}
HTTP 200
[Captures]
premier: jsonpath "$.lastDownloaded"
[Asserts]
jsonpath "$.lastDownloaded" != null

GET {{base}}/repository/{{n}}/a.txt
[BasicAuth]
{{utilisateur}}: {{mot_de_passe}}
[Options]
delay: 3000
HTTP 200

GET {{base}}/repository/{{n}}/a.txt
[BasicAuth]
{{utilisateur}}: {{mot_de_passe}}
HTTP 200

GET {{base}}/api/v1/assets/{{a}}
HTTP 200
[Asserts]
jsonpath "$.lastDownloaded" == "{{premier}}"

DELETE {{base}}/api/v1/repositories/{{n}}
X-XSRF-TOKEN: {{xsrf}}
HTTP 204

DELETE {{base}}/api/v1/capabilities/{{c}}
X-XSRF-TOKEN: {{xsrf}}
HTTP 204
