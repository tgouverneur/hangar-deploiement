# F-SECURITE-079 : protection anti-CSRF : une écriture par cookie de session sans X-XSRF-TOKEN (ou faux) est refusée.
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

POST {{base}}/api/v1/security/privileges
{
  "name": "csrf-{{newUuid}}",
  "type": "wildcard",
  "properties": {"pattern": "x:read"}
}
HTTP 403
[Asserts]
jsonpath "$.code" == "auth.csrf"

POST {{base}}/api/v1/security/privileges
X-XSRF-TOKEN: faux
{
  "name": "csrf-{{newUuid}}",
  "type": "wildcard",
  "properties": {"pattern": "x:read"}
}
HTTP 403
[Asserts]
jsonpath "$.code" == "auth.csrf"
