# F-DEPOTS-083, F-DEPOTS-082 : aperçu d'une politique sur le contenu réel (raccord CONTENU) : le motif de nom retient
# docs/a.txt de demo-raw ; « garder les N dernières versions » est un critère accepté (Q-DEPOTS-002) ; sans critère : refus.
POST {{base}}/api/v1/session
{"username": "{{utilisateur}}", "password": "{{mot_de_passe}}"}
HTTP 200
[Captures]
xsrf: cookie "XSRF-TOKEN"

POST {{base}}/api/v1/cleanup-previews
X-XSRF-TOKEN: {{xsrf}}
{"repository": "demo-raw", "format": "raw", "criteria": {"fileNamePattern": ".*a\\.txt"}}
HTTP 200
[Asserts]
jsonpath "$.total" == 1
jsonpath "$.items[0].name" == "docs/a.txt"

POST {{base}}/api/v1/cleanup-previews
X-XSRF-TOKEN: {{xsrf}}
{"repository": "demo-raw", "format": "raw", "criteria": {"publishedMoreThanDays": 3650}}
HTTP 200
[Asserts]
jsonpath "$.total" == 0

POST {{base}}/api/v1/cleanup-previews
X-XSRF-TOKEN: {{xsrf}}
{"repository": "demo-raw", "format": "raw", "criteria": {}}
HTTP 400
[Asserts]
jsonpath "$.errors[0].code" == "depots.cleanup-policy.criteria.none"
