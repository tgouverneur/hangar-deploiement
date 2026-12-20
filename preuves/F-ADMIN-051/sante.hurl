# F-ADMIN-051 : contrôles de santé de chaque instance (nom, état, message) ; F-ADMIN-050 : vue de la grappe.
GET {{base}}/api/v1/health
HTTP 401
[Asserts]
header "Content-Type" contains "application/problem+json"

POST {{base}}/api/v1/session
{
  "username": "{{utilisateur}}",
  "password": "{{mot_de_passe}}"
}
HTTP 200
[Asserts]
jsonpath "$.authenticated" == true
GET {{base}}/api/v1/health
HTTP 200
[Captures]
i1: jsonpath "$.items[0].instance.id"
i2: jsonpath "$.items[1].instance.id"
[Asserts]
jsonpath "$.items" count == 2
jsonpath "$.items[*].reachable" not includes false

GET {{base}}/api/v1/health/{{i1}}
HTTP 200
[Asserts]
jsonpath "$.checks[*].name" includes "Scheduler"
jsonpath "$.checks[*].name" includes "Processors"
jsonpath "$.checks[*].name" includes "Read-only mode"
jsonpath "$.checks[*].name" includes "Thread deadlocks"

GET {{base}}/api/v1/health/{{i2}}
HTTP 200
[Asserts]
jsonpath "$.checks[*].name" includes "Encryption key"
