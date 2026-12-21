# F-SECURITE-040 : vérifier la correspondance des utilisateurs (RG-SECURITE-113, 114) contre l'OpenLDAP de la pile :
# ldapuser et ldapdan trouvés, avec nom, courriel et groupe (ldap-developers, ldap-operators) ; filtre qui n'en garde
# qu'un : un seul utilisateur ; mauvais mot de passe système : échec ; alice : 403.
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

POST {{base}}/api/v1/security/ldap/verify-user-mapping
X-XSRF-TOKEN: {{xsrf}}
{"serverId": "{{demo}}", "connection": {"name": "Demo directory", "protocol": "ldap", "host": "openldap", "port": 389, "useTrustStore": false, "searchBase": "dc=example,dc=org", "authScheme": "simple", "saslRealm": null, "authUsername": "cn=readonly,dc=example,dc=org", "connectionTimeoutSeconds": 30, "retryDelaySeconds": 300, "maxIncidents": 3, "authPassword": null}, "userAndGroup": {"userBaseDn": "ou=people", "userSubtree": false, "userObjectClass": "inetOrgPerson", "userLdapFilter": null, "userIdAttribute": "uid", "userRealNameAttribute": "cn", "userEmailAttribute": "mail", "userPasswordAttribute": null, "ldapGroupsAsRoles": true, "groupType": "static", "groupBaseDn": "ou=groups", "groupSubtree": false, "groupObjectClass": "groupOfUniqueNames", "groupIdAttribute": "cn", "groupMemberAttribute": "uniqueMember", "groupMemberFormat": "uid=${username},ou=people,dc=example,dc=org", "userMemberOfAttribute": null}}
HTTP 200
[Asserts]
jsonpath "$.success" == true
jsonpath "$.users[*].userId" includes "ldapuser"
jsonpath "$.users[*].userId" includes "ldapdan"
jsonpath "$.users[?(@.userId=='ldapuser')].email" includes "ldapuser@example.org"
jsonpath "$.users[?(@.userId=='ldapuser')].name" includes "Ldap User"
jsonpath "$.users[?(@.userId=='ldapuser')].roles[*]" includes "ldap-developers"
jsonpath "$.users[?(@.userId=='ldapdan')].roles[*]" includes "ldap-operators"

POST {{base}}/api/v1/security/ldap/verify-user-mapping
X-XSRF-TOKEN: {{xsrf}}
{"serverId": "{{demo}}", "connection": {"name": "Demo directory", "protocol": "ldap", "host": "openldap", "port": 389, "useTrustStore": false, "searchBase": "dc=example,dc=org", "authScheme": "simple", "saslRealm": null, "authUsername": "cn=readonly,dc=example,dc=org", "connectionTimeoutSeconds": 30, "retryDelaySeconds": 300, "maxIncidents": 3, "authPassword": null}, "userAndGroup": {"userBaseDn": "ou=people", "userSubtree": false, "userObjectClass": "inetOrgPerson", "userLdapFilter": "(uid=ldapdan)", "userIdAttribute": "uid", "userRealNameAttribute": "cn", "userEmailAttribute": "mail", "userPasswordAttribute": null, "ldapGroupsAsRoles": true, "groupType": "static", "groupBaseDn": "ou=groups", "groupSubtree": false, "groupObjectClass": "groupOfUniqueNames", "groupIdAttribute": "cn", "groupMemberAttribute": "uniqueMember", "groupMemberFormat": "uid=${username},ou=people,dc=example,dc=org", "userMemberOfAttribute": null}}
HTTP 200
[Asserts]
jsonpath "$.success" == true
jsonpath "$.users" count == 1
jsonpath "$.users[0].userId" == "ldapdan"

POST {{base}}/api/v1/security/ldap/verify-user-mapping
X-XSRF-TOKEN: {{xsrf}}
{"serverId": null, "connection": {"name": "Proof directory", "protocol": "ldap", "host": "openldap", "port": 389, "useTrustStore": false, "searchBase": "dc=example,dc=org", "authScheme": "simple", "saslRealm": null, "authUsername": "cn=readonly,dc=example,dc=org", "connectionTimeoutSeconds": 30, "retryDelaySeconds": 300, "maxIncidents": 3, "authPassword": "faux-mot-de-passe-de-preuve"}, "userAndGroup": {"userBaseDn": "ou=people", "userSubtree": false, "userObjectClass": "inetOrgPerson", "userLdapFilter": null, "userIdAttribute": "uid", "userRealNameAttribute": "cn", "userEmailAttribute": "mail", "userPasswordAttribute": null, "ldapGroupsAsRoles": true, "groupType": "static", "groupBaseDn": "ou=groups", "groupSubtree": false, "groupObjectClass": "groupOfUniqueNames", "groupIdAttribute": "cn", "groupMemberAttribute": "uniqueMember", "groupMemberFormat": "uid=${username},ou=people,dc=example,dc=org", "userMemberOfAttribute": null}}
HTTP 200
[Asserts]
jsonpath "$.success" == false
jsonpath "$.reason" == "bad-credentials"

POST {{base}}/api/v1/session
{"username": "alice", "password": "demo-alice-2026"}
HTTP 200

POST {{base}}/api/v1/security/ldap/verify-user-mapping
X-XSRF-TOKEN: {{xsrf}}
{"serverId": "{{demo}}", "connection": {"name": "Demo directory", "protocol": "ldap", "host": "openldap", "port": 389, "useTrustStore": false, "searchBase": "dc=example,dc=org", "authScheme": "simple", "saslRealm": null, "authUsername": "cn=readonly,dc=example,dc=org", "connectionTimeoutSeconds": 30, "retryDelaySeconds": 300, "maxIncidents": 3, "authPassword": null}, "userAndGroup": {"userBaseDn": "ou=people", "userSubtree": false, "userObjectClass": "inetOrgPerson", "userLdapFilter": null, "userIdAttribute": "uid", "userRealNameAttribute": "cn", "userEmailAttribute": "mail", "userPasswordAttribute": null, "ldapGroupsAsRoles": true, "groupType": "static", "groupBaseDn": "ou=groups", "groupSubtree": false, "groupObjectClass": "groupOfUniqueNames", "groupIdAttribute": "cn", "groupMemberAttribute": "uniqueMember", "groupMemberFormat": "uid=${username},ou=people,dc=example,dc=org", "userMemberOfAttribute": null}}
HTTP 403
