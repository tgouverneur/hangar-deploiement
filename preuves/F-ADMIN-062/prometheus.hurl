# F-ADMIN-062 : métriques au format Prometheus (texte « # TYPE »).
POST {{base}}/api/v1/session
{
  "username": "{{utilisateur}}",
  "password": "{{mot_de_passe}}"
}
HTTP 200
[Asserts]
jsonpath "$.authenticated" == true
GET {{base}}/api/v1/metrics/prometheus
HTTP 200
[Asserts]
header "Content-Type" contains "text/plain"
body contains "# TYPE"
