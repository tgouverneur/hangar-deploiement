# F-SOCLE-068 : erreurs de l'API en document de problème (RFC 9457), jamais une page HTML du serveur HTTP.
GET {{base}}/api/v1/ui/state?known=pas-de-deux-points
HTTP 400
[Asserts]
header "Content-Type" contains "application/problem+json"
jsonpath "$.status" == 400
body not contains "<html"
