# F-FORMATS-088 : formats activés, réglage partagé lu par l'API, modifiable après le setup (RG-FORMATS-148, RG-FORMATS-149 ;
# hypothèse de Q-FORMATS-010). Sur la pile de démonstration (tous les formats activés, dépôts maven par défaut) : rien n'est
# changé, seuls les refus sont joués. La bascule réelle (setup, coupé, rallumé) : scénario de F-FORMATS-089 et -090.
# Sans identifiants et sans droit : sans-droit.hurl.
POST {{base}}/api/v1/session
{"username": "{{utilisateur}}", "password": "{{mot_de_passe}}"}
HTTP 200
[Captures]
xsrf: cookie "XSRF-TOKEN"

GET {{base}}/api/v1/formats
HTTP 200
[Asserts]
jsonpath "$.items" count == 7
jsonpath "$.items[0].format" == "maven2"
jsonpath "$.items[0].label" == "Maven 2 (mvn, Gradle)"
jsonpath "$.items[0].enabled" == true
jsonpath "$.items[0].repositories" >= 4
jsonpath "$.items[1].format" == "apt"
jsonpath "$.items[1].label" == "APT (Debian, Ubuntu)"
jsonpath "$.items[2].format" == "raw"
jsonpath "$.items[3].format" == "docker"
jsonpath "$.items[3].label" == "Docker (docker, OCI images, Helm OCI charts)"
jsonpath "$.items[4].format" == "npm"
jsonpath "$.items[5].format" == "pypi"
jsonpath "$.items[6].format" == "helm"
jsonpath "$.items[6].label" == "Helm (chart repositories)"

# Format inconnu : 404.
PUT {{base}}/api/v1/formats/conan
X-XSRF-TOKEN: {{xsrf}}
{"enabled": false}
HTTP 404

# enabled absent : 400, champ enabled.
PUT {{base}}/api/v1/formats/maven2
X-XSRF-TOKEN: {{xsrf}}
{}
HTTP 400
[Asserts]
jsonpath "$.errors[0].field" == "enabled"
jsonpath "$.errors[0].code" == "value.required"

# Même état : 200, rien ne change.
PUT {{base}}/api/v1/formats/maven2
X-XSRF-TOKEN: {{xsrf}}
{"enabled": true}
HTTP 200
[Asserts]
jsonpath "$.format" == "maven2"
jsonpath "$.enabled" == true
jsonpath "$.repositories" >= 4

# RG-FORMATS-149 : maven2 a encore ses dépôts : 409 format.in-use, qui les nomme.
PUT {{base}}/api/v1/formats/maven2
X-XSRF-TOKEN: {{xsrf}}
{"enabled": false}
HTTP 409
[Asserts]
jsonpath "$.code" == "format.in-use"
jsonpath "$.detail" startsWith "The maven2 format still has repositories: "
jsonpath "$.detail" contains "maven-releases"
jsonpath "$.detail" endsWith ". Delete them first."

GET {{base}}/api/v1/formats
HTTP 200
[Asserts]
jsonpath "$.items[0].enabled" == true
