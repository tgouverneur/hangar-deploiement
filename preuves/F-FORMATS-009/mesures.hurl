# F-FORMATS-009 : mesures du temps des requêtes de dépôt, par format et genre, dans les métriques Prometheus.
POST {{base}}/api/v1/session
{"username": "{{utilisateur}}", "password": "{{mot_de_passe}}"}
HTTP 200
[Captures]
xsrf: cookie "XSRF-TOKEN"

GET {{base}}/repository/demo-raw/docs/guide.txt
[BasicAuth]
{{utilisateur}}: {{mot_de_passe}}
HTTP 200

GET {{base}}/api/v1/metrics/prometheus
HTTP 200
[Asserts]
body contains "hangar_repository_requests_seconds_count{format=\"raw\""
