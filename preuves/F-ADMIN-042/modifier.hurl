# F-ADMIN-042 : changer le niveau d'un journaliseur existant (WARN puis ERROR). F-ADMIN-043 : remis au niveau par défaut.
POST {{base}}/api/v1/session
{
  "username": "{{utilisateur}}",
  "password": "{{mot_de_passe}}"
}
HTTP 200
[Captures]
xsrf: cookie "XSRF-TOKEN"
[Asserts]
jsonpath "$.authenticated" == true
POST {{base}}/api/v1/log-levels
X-XSRF-TOKEN: {{xsrf}}
{ "name": "com.example.preuve42", "level": "WARN" }
HTTP 200
[Asserts]
jsonpath "$.level" == "WARN"

POST {{base}}/api/v1/log-levels
X-XSRF-TOKEN: {{xsrf}}
{ "name": "com.example.preuve42", "level": "ERROR" }
HTTP 200
[Asserts]
jsonpath "$.level" == "ERROR"

DELETE {{base}}/api/v1/log-levels/com.example.preuve42
X-XSRF-TOKEN: {{xsrf}}
HTTP 204
[Asserts]
bytes count == 0
