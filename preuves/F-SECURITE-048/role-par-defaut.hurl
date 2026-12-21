# F-SECURITE-048 : royaume « Default role » (RG-SECURITE-069), par la capacité « Default role » de la démonstration (rôle
# demo-signed-in : search:read). ldapdan (annuaire, aucun rôle de correspondance) n'a que ce privilège. Capacité coupée :
# le royaume default-role quitte les royaumes actifs, ldapdan n'a plus aucun privilège (sur les deux instances, en 5 s au
# plus, D-009) ; remise : le royaume revient en dernier et ldapdan retrouve search:read. Un visiteur ne l'a jamais.
GET {{base}}/api/v1/session
[BasicAuth]
ldapdan: {{ldap_mot_de_passe}}
HTTP 200
[Captures]
xsrf: cookie "XSRF-TOKEN"
[Asserts]
jsonpath "$.privileges" contains "search:read"

POST {{base}}/api/v1/session
{"username": "{{utilisateur}}", "password": "{{mot_de_passe}}"}
HTTP 200

GET {{base}}/api/v1/capabilities
HTTP 200
[Captures]
cap: jsonpath "$.items[?(@.typeId=='defaultrole')].id" nth 0
[Asserts]
jsonpath "$.items[?(@.typeId=='defaultrole')].state" contains "active"

GET {{base}}/api/v1/security/realms
HTTP 200
[Asserts]
jsonpath "$.active[-1:]" contains "default-role"

PUT {{base}}/api/v1/capabilities/{{cap}}
X-XSRF-TOKEN: {{xsrf}}
{"enabled": false, "notes": "Demonstration", "properties": {"role": "demo-signed-in"}}
HTTP 200

GET {{base}}/api/v1/security/realms
HTTP 200
[Asserts]
jsonpath "$.active" not contains "default-role"
jsonpath "$.active" contains "ldap"

GET {{base}}/api/v1/session
[BasicAuth]
ldapdan: {{ldap_mot_de_passe}}
[Options]
retry: 30
retry-interval: 200
HTTP 200
[Asserts]
jsonpath "$.privileges" not contains "search:read"

GET {{base}}/api/v1/session
[BasicAuth]
ldapdan: {{ldap_mot_de_passe}}
[Options]
retry: 30
retry-interval: 200
HTTP 200
[Asserts]
jsonpath "$.privileges" not contains "search:read"

PUT {{base}}/api/v1/capabilities/{{cap}}
X-XSRF-TOKEN: {{xsrf}}
{"enabled": true, "notes": "Demonstration", "properties": {"role": "demo-signed-in"}}
HTTP 200
[Asserts]
jsonpath "$.state" == "active"

GET {{base}}/api/v1/security/realms
HTTP 200
[Asserts]
jsonpath "$.active[-1:]" contains "default-role"

GET {{base}}/api/v1/session
[BasicAuth]
ldapdan: {{ldap_mot_de_passe}}
[Options]
retry: 30
retry-interval: 200
HTTP 200
[Asserts]
jsonpath "$.privileges" contains "search:read"

GET {{base}}/api/v1/session
[BasicAuth]
ldapdan: {{ldap_mot_de_passe}}
[Options]
retry: 30
retry-interval: 200
HTTP 200
[Asserts]
jsonpath "$.privileges" contains "search:read"
