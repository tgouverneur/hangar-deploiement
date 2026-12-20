# F-FORMATS-036 : dépôts maven par défaut au premier démarrage : maven-releases (RELEASE), maven-snapshots (SNAPSHOT),
# maven-central (proxy de Maven Central), maven-public (groupe des trois).
POST {{base}}/api/v1/session
{"username": "{{utilisateur}}", "password": "{{mot_de_passe}}"}
HTTP 200
[Captures]
xsrf: cookie "XSRF-TOKEN"

GET {{base}}/api/v1/repositories/maven-releases
HTTP 200
[Asserts]
jsonpath "$.maven.versionPolicy" == "RELEASE"
jsonpath "$.kind" == "hosted"

GET {{base}}/api/v1/repositories/maven-snapshots
HTTP 200
[Asserts]
jsonpath "$.maven.versionPolicy" == "SNAPSHOT"

GET {{base}}/api/v1/repositories/maven-central
HTTP 200
[Asserts]
jsonpath "$.kind" == "proxy"
jsonpath "$.proxy.remoteUrl" contains "maven"

GET {{base}}/api/v1/repositories/maven-public
HTTP 200
[Asserts]
jsonpath "$.kind" == "group"
jsonpath "$.group.memberNames" contains "maven-releases"
jsonpath "$.group.memberNames" contains "maven-central"
