# F-SOCLE-044 : interdiction d'encadrement : X-Frame-Options DENY sur l'API et les pages.
GET {{base}}/api/v1/session
HTTP 200
[Asserts]
header "X-Frame-Options" == "DENY"

GET {{base}}/
HTTP 200
[Asserts]
header "X-Frame-Options" == "DENY"
