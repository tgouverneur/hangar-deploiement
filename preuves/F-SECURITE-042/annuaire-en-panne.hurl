# F-SECURITE-042 : règles de connexion (RG-SECURITE-111, Q-SECURITE-002) : un annuaire injoignable (port fermé) placé avant
# celui de la démonstration n'empêche pas ldapuser de se connecter : Hangar passe à l'annuaire suivant, sans attendre (chaque
# connexion en moins de 5 s), y compris après la mise de côté (au-delà de 3 échecs). Ordre remis, annuaire retiré. La pile
# n'a que l'annuaire de la démonstration (contrôlé au début).
GET {{base}}/api/v1/session
HTTP 200
[Captures]
xsrf: cookie "XSRF-TOKEN"

POST {{base}}/api/v1/session
{"username": "{{utilisateur}}", "password": "{{mot_de_passe}}"}
HTTP 200

GET {{base}}/api/v1/security/ldap/servers
HTTP 200
[Captures]
demo: jsonpath "$.items[?(@.name=='Demo directory')].id" nth 0
[Asserts]
jsonpath "$.items" count == 1

POST {{base}}/api/v1/security/ldap/servers
X-XSRF-TOKEN: {{xsrf}}
{"connection": {"name": "Unreachable directory {{newUuid}}", "protocol": "ldap", "host": "openldap", "port": 1, "useTrustStore": false, "searchBase": "dc=example,dc=org", "authScheme": "none", "saslRealm": null, "authUsername": null, "connectionTimeoutSeconds": 30, "retryDelaySeconds": 300, "maxIncidents": 3, "authPassword": null}, "userAndGroup": {"userBaseDn": "ou=people", "userSubtree": false, "userObjectClass": "inetOrgPerson", "userLdapFilter": null, "userIdAttribute": "uid", "userRealNameAttribute": "cn", "userEmailAttribute": "mail", "userPasswordAttribute": null, "ldapGroupsAsRoles": true, "groupType": "static", "groupBaseDn": "ou=groups", "groupSubtree": false, "groupObjectClass": "groupOfUniqueNames", "groupIdAttribute": "cn", "groupMemberAttribute": "uniqueMember", "groupMemberFormat": "uid=${username},ou=people,dc=example,dc=org", "userMemberOfAttribute": null}}
HTTP 201
[Captures]
panne: jsonpath "$.id"

PUT {{base}}/api/v1/security/ldap/server-order
X-XSRF-TOKEN: {{xsrf}}
{"ids": ["{{panne}}", "{{demo}}"]}
HTTP 200
[Asserts]
jsonpath "$.items[0].id" == "{{panne}}"

GET {{base}}/api/v1/session
[BasicAuth]
ldapuser: {{ldap_mot_de_passe}}
HTTP 200
[Asserts]
jsonpath "$.userId" == "ldapuser"
duration < 5000

GET {{base}}/api/v1/session
[BasicAuth]
ldapuser: {{ldap_mot_de_passe}}
HTTP 200
[Asserts]
jsonpath "$.userId" == "ldapuser"
duration < 5000

GET {{base}}/api/v1/session
[BasicAuth]
ldapuser: {{ldap_mot_de_passe}}
HTTP 200
[Asserts]
jsonpath "$.userId" == "ldapuser"
duration < 5000

GET {{base}}/api/v1/session
[BasicAuth]
ldapuser: {{ldap_mot_de_passe}}
HTTP 200
[Asserts]
jsonpath "$.userId" == "ldapuser"
duration < 5000

GET {{base}}/api/v1/session
[BasicAuth]
ldapuser: {{ldap_mot_de_passe}}
HTTP 200
[Asserts]
jsonpath "$.userId" == "ldapuser"
duration < 5000
PUT {{base}}/api/v1/security/ldap/server-order
X-XSRF-TOKEN: {{xsrf}}
{"ids": ["{{demo}}", "{{panne}}"]}
HTTP 200

DELETE {{base}}/api/v1/security/ldap/servers/{{panne}}
X-XSRF-TOKEN: {{xsrf}}
HTTP 204
