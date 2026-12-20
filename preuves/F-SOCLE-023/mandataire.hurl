# F-SOCLE-023 : en-têtes de mandataire : un en-tête Forwarded mal formé est refusé (400) ; X-Forwarded-Proto pris en compte.
GET {{base}}/api/v1/session
Forwarded: for=a,proto=https
HTTP 400
[Asserts]
bytes count == 0

GET {{base}}/api/v1/session
X-Forwarded-Proto: https
HTTP 200
[Asserts]
jsonpath "$.authenticated" == false
