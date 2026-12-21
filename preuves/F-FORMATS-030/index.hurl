# F-FORMATS-030, -035, -058, -059 (même parcours dans les quatre dossiers) : index Maven (.index) d'un dépôt hosted, d'un
# proxy et d'un groupe, publié par la tâche « Maven: publish index files » et retiré par « Maven: remove index files »
# (RG-FORMATS-070, -087, -089). Avant publication : 404 ; hosted publié : nexus-maven-repository-index.properties et .gz
# servis au nom du dépôt ; proxy (distant = le hosted de la pile, par le répartiteur) : index du distant téléchargé et
# servi tel quel ; groupe : 404 tant que la tâche ne l'a pas publié, puis son propre index (fusion des membres) ; retrait
# du hosted : 404, l'index du groupe reste. Tâche sur un dépôt d'un autre format : refusée.
POST {{base}}/api/v1/session
{"username": "{{utilisateur}}", "password": "{{mot_de_passe}}"}
HTTP 200
[Captures]
xsrf: cookie "XSRF-TOKEN"

POST {{base}}/api/v1/repositories
X-XSRF-TOKEN: {{xsrf}}
{"name": "preuve-idx-h-{{newUuid}}", "format": "maven2", "kind": "hosted", "online": true, "storage": {"name": "default", "checkContentType": false}, "hosted": {"uploadPolicy": "ALLOW"}, "maven": {"versionPolicy": "RELEASE", "layoutPolicy": "STRICT", "contentDisposition": "INLINE"}}
HTTP 201
[Captures]
h: jsonpath "$.name"

PUT {{base}}/repository/{{h}}/com/example/preuve-index/1.0/preuve-index-1.0.pom
Content-Type: application/xml
[BasicAuth]
{{utilisateur}}: {{mot_de_passe}}
[Options]
retry: 30
retry-interval: 200
```
<project><modelVersion>4.0.0</modelVersion><groupId>com.example</groupId><artifactId>preuve-index</artifactId><version>1.0</version><name>Preuve index</name></project>
```
HTTP 201

PUT {{base}}/repository/{{h}}/com/example/preuve-index/1.0/preuve-index-1.0.jar
Content-Type: application/java-archive
[BasicAuth]
{{utilisateur}}: {{mot_de_passe}}
```
preuve index maven
```
HTTP 201

GET {{base}}/repository/{{h}}/.index/nexus-maven-repository-index.properties
[BasicAuth]
{{utilisateur}}: {{mot_de_passe}}
HTTP 404

POST {{base}}/api/v1/repositories
X-XSRF-TOKEN: {{xsrf}}
{"name": "preuve-idx-p-{{newUuid}}", "format": "maven2", "kind": "proxy", "online": true, "storage": {"name": "default", "checkContentType": false}, "maven": {"versionPolicy": "RELEASE", "layoutPolicy": "PERMISSIVE", "contentDisposition": "INLINE"}, "proxy": {"remoteUrl": "http://repartiteur:8080/repository/{{h}}/", "componentMaxAgeMinutes": 1440, "metadataMaxAgeMinutes": 1440}, "negativeCache": {"enabled": false, "ttlMinutes": 1440}, "httpClient": {"blocked": false, "autoBlock": false, "authentication": {"type": "username", "username": "{{utilisateur}}", "password": "{{mot_de_passe}}"}}}
HTTP 201
[Captures]
p: jsonpath "$.name"

POST {{base}}/api/v1/repositories
X-XSRF-TOKEN: {{xsrf}}
{"name": "preuve-idx-g-{{newUuid}}", "format": "maven2", "kind": "group", "online": true, "storage": {"name": "default", "checkContentType": false}, "maven": {"versionPolicy": "RELEASE", "layoutPolicy": "STRICT", "contentDisposition": "INLINE"}, "group": {"memberNames": ["{{h}}", "{{p}}"]}}
HTTP 201
[Captures]
g: jsonpath "$.name"

POST {{base}}/api/v1/repositories
X-XSRF-TOKEN: {{xsrf}}
{"name": "preuve-idx-r-{{newUuid}}", "format": "raw", "kind": "hosted", "online": true, "storage": {"name": "default", "checkContentType": false}, "hosted": {"uploadPolicy": "ALLOW"}, "raw": {"contentDisposition": "INLINE"}}
HTTP 201
[Captures]
r: jsonpath "$.name"

# Tâche sur un dépôt raw : refusée à l'exécution (pas un dépôt maven2).
POST {{base}}/api/v1/tasks
X-XSRF-TOKEN: {{xsrf}}
{"kind": "maven.publish-index", "name": "Preuve index raw {{newUuid}}", "enabled": true, "notifyOn": "failure", "properties": {"repositoryName": "{{r}}"}, "frequency": {"kind": "on-demand"}}
HTTP 201
[Captures]
traw: jsonpath "$.id"

POST {{base}}/api/v1/tasks/{{traw}}/run
X-XSRF-TOKEN: {{xsrf}}
HTTP 200

GET {{base}}/api/v1/tasks/{{traw}}
[Options]
retry: 60
retry-interval: 500
HTTP 200
[Asserts]
jsonpath "$.lastRun.outcome" == "failed"

# Publication du hosted.
POST {{base}}/api/v1/tasks
X-XSRF-TOKEN: {{xsrf}}
{"kind": "maven.publish-index", "name": "Preuve index hosted {{newUuid}}", "enabled": true, "notifyOn": "failure", "properties": {"repositoryName": "{{h}}"}, "frequency": {"kind": "on-demand"}}
HTTP 201
[Captures]
th: jsonpath "$.id"

POST {{base}}/api/v1/tasks/{{th}}/run
X-XSRF-TOKEN: {{xsrf}}
HTTP 200

GET {{base}}/api/v1/tasks/{{th}}
[Options]
retry: 60
retry-interval: 500
HTTP 200
[Asserts]
jsonpath "$.lastRun.outcome" == "succeeded"

GET {{base}}/repository/{{h}}/.index/nexus-maven-repository-index.properties
[BasicAuth]
{{utilisateur}}: {{mot_de_passe}}
HTTP 200
[Asserts]
body contains "nexus.index.id={{h}}"
body contains "nexus.index.chain-id"

GET {{base}}/repository/{{h}}/.index/nexus-maven-repository-index.gz
[BasicAuth]
{{utilisateur}}: {{mot_de_passe}}
HTTP 200
[Asserts]
bytes startsWith hex,1f8b;

# Groupe : pas d'index tant que la tâche ne l'a pas publié (il ne sert pas celui de ses membres).
GET {{base}}/repository/{{g}}/.index/nexus-maven-repository-index.properties
[BasicAuth]
{{utilisateur}}: {{mot_de_passe}}
HTTP 404

# Proxy : l'index téléchargé du distant (RG-FORMATS-070 ; comme l'origine, publishProxyIndex) : .properties et .gz du
# distant, même identifiant et même chaîne.
POST {{base}}/api/v1/tasks
X-XSRF-TOKEN: {{xsrf}}
{"kind": "maven.publish-index", "name": "Preuve index proxy {{newUuid}}", "enabled": true, "notifyOn": "failure", "properties": {"repositoryName": "{{p}}"}, "frequency": {"kind": "on-demand"}}
HTTP 201
[Captures]
tp: jsonpath "$.id"

POST {{base}}/api/v1/tasks/{{tp}}/run
X-XSRF-TOKEN: {{xsrf}}
HTTP 200

GET {{base}}/api/v1/tasks/{{tp}}
[Options]
retry: 60
retry-interval: 500
HTTP 200
[Asserts]
jsonpath "$.lastRun.outcome" == "succeeded"

GET {{base}}/repository/{{p}}/.index/nexus-maven-repository-index.properties
[BasicAuth]
{{utilisateur}}: {{mot_de_passe}}
HTTP 200
[Asserts]
body contains "nexus.index.id={{h}}"

GET {{base}}/repository/{{p}}/.index/nexus-maven-repository-index.gz
[BasicAuth]
{{utilisateur}}: {{mot_de_passe}}
HTTP 200
[Asserts]
bytes startsWith hex,1f8b;

# Groupe publié.
POST {{base}}/api/v1/tasks
X-XSRF-TOKEN: {{xsrf}}
{"kind": "maven.publish-index", "name": "Preuve index groupe {{newUuid}}", "enabled": true, "notifyOn": "failure", "properties": {"repositoryName": "{{g}}"}, "frequency": {"kind": "on-demand"}}
HTTP 201
[Captures]
tg: jsonpath "$.id"

POST {{base}}/api/v1/tasks/{{tg}}/run
X-XSRF-TOKEN: {{xsrf}}
HTTP 200

GET {{base}}/api/v1/tasks/{{tg}}
[Options]
retry: 60
retry-interval: 500
HTTP 200
[Asserts]
jsonpath "$.lastRun.outcome" == "succeeded"

GET {{base}}/repository/{{g}}/.index/nexus-maven-repository-index.properties
[BasicAuth]
{{utilisateur}}: {{mot_de_passe}}
HTTP 200
[Asserts]
body contains "nexus.index.id={{g}}"

GET {{base}}/repository/{{g}}/.index/nexus-maven-repository-index.gz
[BasicAuth]
{{utilisateur}}: {{mot_de_passe}}
HTTP 200
[Asserts]
bytes startsWith hex,1f8b;

# Retrait de l'index du hosted : 404 ; celui du groupe reste.
POST {{base}}/api/v1/tasks
X-XSRF-TOKEN: {{xsrf}}
{"kind": "maven.unpublish-index", "name": "Preuve retrait index {{newUuid}}", "enabled": true, "notifyOn": "failure", "properties": {"repositoryName": "{{h}}"}, "frequency": {"kind": "on-demand"}}
HTTP 201
[Captures]
tu: jsonpath "$.id"

POST {{base}}/api/v1/tasks/{{tu}}/run
X-XSRF-TOKEN: {{xsrf}}
HTTP 200

GET {{base}}/api/v1/tasks/{{tu}}
[Options]
retry: 60
retry-interval: 500
HTTP 200
[Asserts]
jsonpath "$.lastRun.outcome" == "succeeded"

GET {{base}}/repository/{{h}}/.index/nexus-maven-repository-index.properties
[BasicAuth]
{{utilisateur}}: {{mot_de_passe}}
HTTP 404

GET {{base}}/repository/{{h}}/.index/nexus-maven-repository-index.gz
[BasicAuth]
{{utilisateur}}: {{mot_de_passe}}
HTTP 404

GET {{base}}/repository/{{g}}/.index/nexus-maven-repository-index.properties
[BasicAuth]
{{utilisateur}}: {{mot_de_passe}}
HTTP 200
[Asserts]
body contains "nexus.index.id={{g}}"

DELETE {{base}}/api/v1/tasks/{{traw}}
X-XSRF-TOKEN: {{xsrf}}
HTTP 204

DELETE {{base}}/api/v1/tasks/{{th}}
X-XSRF-TOKEN: {{xsrf}}
HTTP 204

DELETE {{base}}/api/v1/tasks/{{tp}}
X-XSRF-TOKEN: {{xsrf}}
HTTP 204

DELETE {{base}}/api/v1/tasks/{{tg}}
X-XSRF-TOKEN: {{xsrf}}
HTTP 204

DELETE {{base}}/api/v1/tasks/{{tu}}
X-XSRF-TOKEN: {{xsrf}}
HTTP 204

DELETE {{base}}/api/v1/repositories/{{g}}
X-XSRF-TOKEN: {{xsrf}}
HTTP 204

DELETE {{base}}/api/v1/repositories/{{p}}
X-XSRF-TOKEN: {{xsrf}}
HTTP 204

DELETE {{base}}/api/v1/repositories/{{h}}
X-XSRF-TOKEN: {{xsrf}}
HTTP 204

DELETE {{base}}/api/v1/repositories/{{r}}
X-XSRF-TOKEN: {{xsrf}}
HTTP 204
