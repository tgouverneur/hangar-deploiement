# F-SECURITE-037 : ordre de consultation des annuaires (RG-SECURITE-107, 112) : un annuaire ajouté vient en dernier ; mis
# en tête, il prend l'ordre 1 et l'annuaire de la démonstration passe 2 ; liste incomplète ou en double : 400 ; alice
# (sans ldap:update) : 403. Ordre remis comme avant, annuaire de la preuve supprimé. La pile n'a que l'annuaire de la
# démonstration (contrôlé au début).
GET {{base}}/api/v1/session
HTTP 200
[Captures]
xsrf: cookie "XSRF-TOKEN"

POST {{base}}/api/v1/session
{"username": "{{utilisateur}}", "password": "{{mot_de_passe}}"}
HTTP 200
[Asserts]
jsonpath "$.authenticated" == true

GET {{base}}/api/v1/security/ldap/servers
HTTP 200
[Captures]
demo: jsonpath "$.items[?(@.name=='Demo directory')].id" nth 0
[Asserts]
jsonpath "$.items" count == 1

POST {{base}}/api/v1/security/ldap/servers
X-XSRF-TOKEN: {{xsrf}}
{"connection": {"name": "Proof directory {{newUuid}}", "protocol": "ldap", "host": "openldap", "port": 389, "useTrustStore": false, "searchBase": "dc=example,dc=org", "authScheme": "simple", "saslRealm": null, "authUsername": "cn=readonly,dc=example,dc=org", "connectionTimeoutSeconds": 30, "retryDelaySeconds": 300, "maxIncidents": 3, "authPassword": "{{ldap_lecture}}"}, "userAndGroup": {"userBaseDn": "ou=people", "userSubtree": false, "userObjectClass": "inetOrgPerson", "userLdapFilter": null, "userIdAttribute": "uid", "userRealNameAttribute": "cn", "userEmailAttribute": "mail", "userPasswordAttribute": null, "ldapGroupsAsRoles": true, "groupType": "static", "groupBaseDn": "ou=groups", "groupSubtree": false, "groupObjectClass": "groupOfUniqueNames", "groupIdAttribute": "cn", "groupMemberAttribute": "uniqueMember", "groupMemberFormat": "uid=${username},ou=people,dc=example,dc=org", "userMemberOfAttribute": null}}
HTTP 201
[Captures]
id: jsonpath "$.id"
nom: jsonpath "$.connection.name"
[Asserts]
jsonpath "$.order" == 2

PUT {{base}}/api/v1/security/ldap/server-order
X-XSRF-TOKEN: {{xsrf}}
{"ids": ["{{id}}"]}
HTTP 400

PUT {{base}}/api/v1/security/ldap/server-order
X-XSRF-TOKEN: {{xsrf}}
{"ids": ["{{id}}", "{{id}}"]}
HTTP 400

PUT {{base}}/api/v1/security/ldap/server-order
X-XSRF-TOKEN: {{xsrf}}
{"ids": ["{{id}}", "{{demo}}"]}
HTTP 200
[Asserts]
jsonpath "$.items[0].id" == "{{id}}"
jsonpath "$.items[0].order" == 1
jsonpath "$.items[1].id" == "{{demo}}"
jsonpath "$.items[1].order" == 2

GET {{base}}/api/v1/security/ldap/servers
HTTP 200
[Asserts]
jsonpath "$.items[0].id" == "{{id}}"

POST {{base}}/api/v1/session
{"username": "alice", "password": "demo-alice-2026"}
HTTP 200

PUT {{base}}/api/v1/security/ldap/server-order
X-XSRF-TOKEN: {{xsrf}}
{"ids": ["{{demo}}", "{{id}}"]}
HTTP 403

POST {{base}}/api/v1/session
{"username": "{{utilisateur}}", "password": "{{mot_de_passe}}"}
HTTP 200
[Asserts]
jsonpath "$.authenticated" == true

PUT {{base}}/api/v1/security/ldap/server-order
X-XSRF-TOKEN: {{xsrf}}
{"ids": ["{{demo}}", "{{id}}"]}
HTTP 200
[Asserts]
jsonpath "$.items[0].id" == "{{demo}}"

DELETE {{base}}/api/v1/security/ldap/servers/{{id}}
X-XSRF-TOKEN: {{xsrf}}
HTTP 204
