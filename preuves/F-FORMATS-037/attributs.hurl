# F-FORMATS-037 : attributs maven d'un composant déposé par un client (comme mvn deploy) : coordonnées et version de base,
# cherchables (maven.groupId, maven.artifactId, maven.baseVersion) ; type d'emballage lu dans le POM. Un seul contenu depuis la
# vérification de la vague 3.
POST {{base}}/api/v1/session
{"username": "{{utilisateur}}", "password": "{{mot_de_passe}}"}
HTTP 200
[Captures]
xsrf: cookie "XSRF-TOKEN"

POST {{base}}/api/v1/repositories
X-XSRF-TOKEN: {{xsrf}}
{"name": "preuve-{{newUuid}}", "format": "maven2", "kind": "hosted", "online": true, "storage": {"name": "default", "checkContentType": false}, "hosted": {"uploadPolicy": "ALLOW"}, "maven": {"versionPolicy": "SNAPSHOT", "layoutPolicy": "STRICT", "contentDisposition": "INLINE"}}
HTTP 201
[Captures]
n: jsonpath "$.name"

PUT {{base}}/repository/{{n}}/com/example/preuve/1.0-SNAPSHOT/preuve-1.0-20261219.101530-1.pom
Content-Type: application/xml
[BasicAuth]
{{utilisateur}}: {{mot_de_passe}}
[Options]
retry: 30
retry-interval: 200
```
<project><modelVersion>4.0.0</modelVersion><groupId>com.example</groupId><artifactId>preuve</artifactId><version>1.0-SNAPSHOT</version></project>
```
HTTP 201

GET {{base}}/api/v1/search/components?repository={{n}}&maven.groupId=com.example&maven.artifactId=preuve&maven.baseVersion=1.0-SNAPSHOT
HTTP 200
[Asserts]
jsonpath "$.items" count == 1
jsonpath "$.items[0].version" == "1.0-20261219.101530-1"

GET {{base}}/api/v1/search/assets?repository={{n}}&maven.extension=pom
HTTP 200
[Asserts]
jsonpath "$.items" count == 1

DELETE {{base}}/api/v1/repositories/{{n}}
X-XSRF-TOKEN: {{xsrf}}
HTTP 204
