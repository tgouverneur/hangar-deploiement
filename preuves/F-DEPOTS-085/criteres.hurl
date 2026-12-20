# F-DEPOTS-085 : critères de nettoyage offerts par format : maven2 a le type de version, le motif et « garder N versions » ;
# raw a le motif ; npm seulement l'âge et l'usage.
POST {{base}}/api/v1/session
{"username": "{{utilisateur}}", "password": "{{mot_de_passe}}"}
HTTP 200
[Captures]
xsrf: cookie "XSRF-TOKEN"

GET {{base}}/api/v1/cleanup-criteria
HTTP 200
[Asserts]
jsonpath "$.items[?(@.format == 'maven2')].criteria[*]" contains "releaseType"
jsonpath "$.items[?(@.format == 'raw')].criteria[*]" contains "fileNamePattern"
jsonpath "$.items[?(@.format == 'npm')].criteria[*]" not contains "fileNamePattern"
