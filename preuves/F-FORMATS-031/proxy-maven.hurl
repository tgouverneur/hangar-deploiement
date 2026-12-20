# F-FORMATS-031 : maven proxy (maven-central, dépôt par défaut) : un POM et maven-metadata.xml lus sur Maven Central
# (registre public, seule sortie permise, D-003), mis en cache : le fichier est ensuite dans la recherche de maven-central.
# Le groupe maven-public le sert aussi.
POST {{base}}/api/v1/session
{"username": "{{utilisateur}}", "password": "{{mot_de_passe}}"}
HTTP 200
[Captures]
xsrf: cookie "XSRF-TOKEN"

GET {{base}}/repository/maven-central/junit/junit/4.13.1/junit-4.13.1.pom
[BasicAuth]
{{utilisateur}}: {{mot_de_passe}}
HTTP 200
[Asserts]
body contains "<artifactId>junit</artifactId>"

GET {{base}}/repository/maven-central/junit/junit/maven-metadata.xml
[BasicAuth]
{{utilisateur}}: {{mot_de_passe}}
HTTP 200
[Asserts]
body contains "<version>4.13.1</version>"

GET {{base}}/repository/maven-public/junit/junit/4.13.1/junit-4.13.1.pom
[BasicAuth]
{{utilisateur}}: {{mot_de_passe}}
HTTP 200
[Asserts]
body contains "<artifactId>junit</artifactId>"

GET {{base}}/api/v1/search/assets?repository=maven-central&name=junit
HTTP 200
[Asserts]
jsonpath "$.items[*].path" contains "/junit/junit/4.13.1/junit-4.13.1.pom"
