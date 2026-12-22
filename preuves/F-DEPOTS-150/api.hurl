# F-DEPOTS-150 : dépôts par défaut créés par la fin du setup (X-014, RG-DEPOTS-132), plus au premier démarrage : la pile
# passe le setup par [demo] avec la case « Create the default Maven repositories » cochée (F-DEPOTS-151) ; maven-releases,
# maven-snapshots, maven-central, maven-public, une seule fois pour la grappe.
POST {{base}}/api/v1/session
{"username": "{{utilisateur}}", "password": "{{mot_de_passe}}"}
HTTP 200
[Captures]
xsrf: cookie "XSRF-TOKEN"

GET {{base}}/api/v1/repositories?q=maven-
HTTP 200
[Asserts]
jsonpath "$.items[*].name" contains "maven-releases"
jsonpath "$.items[*].name" contains "maven-snapshots"
jsonpath "$.items[*].name" contains "maven-central"
jsonpath "$.items[*].name" contains "maven-public"

GET {{base}}/api/v1/repositories?q=maven-releases
HTTP 200
[Asserts]
jsonpath "$.items[?(@.name == 'maven-releases')]" count == 1
