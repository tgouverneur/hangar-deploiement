# F-DEPOTS-082 : critère d'exclusion « garder les N dernières versions » (maven2, Q-DEPOTS-002 : appliqué), sur le contenu
# réel : demo-maven a lib-demo 1.0 ; tout fichier retenu par le motif, mais la dernière version est gardée.
POST {{base}}/api/v1/session
{"username": "{{utilisateur}}", "password": "{{mot_de_passe}}"}
HTTP 200
[Captures]
xsrf: cookie "XSRF-TOKEN"

GET {{base}}/api/v1/cleanup-criteria
HTTP 200
[Asserts]
jsonpath "$.items[?(@.format == 'maven2')].criteria[*]" contains "keepLatestVersions"
jsonpath "$.items[?(@.format == 'raw')].criteria[*]" not contains "keepLatestVersions"

POST {{base}}/api/v1/cleanup-previews
X-XSRF-TOKEN: {{xsrf}}
{"repository": "demo-maven", "format": "maven2", "criteria": {"fileNamePattern": ".*"}}
HTTP 200
[Asserts]
jsonpath "$.items[*].name" contains "lib-demo"

POST {{base}}/api/v1/cleanup-previews
X-XSRF-TOKEN: {{xsrf}}
{"repository": "demo-maven", "format": "maven2", "criteria": {"fileNamePattern": ".*", "keepLatestVersions": 1}}
HTTP 200
[Asserts]
jsonpath "$.total" == 0
