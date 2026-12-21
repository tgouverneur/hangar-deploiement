# F-SECURITE-033 : créer un annuaire (RG-SECURITE-108, 109, 122) contre l'OpenLDAP de la pile : 201, placé en dernier,
# mot de passe système enregistré mais jamais rendu ; nom déjà pris : 409 ; champ obligatoire manquant : 400 ; alice
# (sans ldap:create) : 403 et rien de créé. L'annuaire de la preuve est supprimé à la fin.
GET {{base}}/api/v1/session
HTTP 200
[Captures]
xsrf: cookie "XSRF-TOKEN"

POST {{base}}/api/v1/session
{"username": "{{utilisateur}}", "password": "{{mot_de_passe}}"}
HTTP 200
[Asserts]
jsonpath "$.authenticated" == true

POST {{base}}/api/v1/security/ldap/servers
X-XSRF-TOKEN: {{xsrf}}
{"connection": {"name": "Proof directory {{newUuid}}", "protocol": "ldap", "host": "openldap", "port": 389, "useTrustStore": false, "searchBase": "dc=example,dc=org", "authScheme": "simple", "saslRealm": null, "authUsername": "cn=readonly,dc=example,dc=org", "connectionTimeoutSeconds": 30, "retryDelaySeconds": 300, "maxIncidents": 3, "authPassword": "{{ldap_lecture}}"}, "userAndGroup": {"userBaseDn": "ou=people", "userSubtree": false, "userObjectClass": "inetOrgPerson", "userLdapFilter": null, "userIdAttribute": "uid", "userRealNameAttribute": "cn", "userEmailAttribute": "mail", "userPasswordAttribute": null, "ldapGroupsAsRoles": true, "groupType": "static", "groupBaseDn": "ou=groups", "groupSubtree": false, "groupObjectClass": "groupOfUniqueNames", "groupIdAttribute": "cn", "groupMemberAttribute": "uniqueMember", "groupMemberFormat": "uid=${username},ou=people,dc=example,dc=org", "userMemberOfAttribute": null}}
HTTP 201
[Captures]
id: jsonpath "$.id"
nom: jsonpath "$.connection.name"
[Asserts]
jsonpath "$.authPasswordSet" == true
jsonpath "$.connection.authPassword" == null
jsonpath "$.url" == "ldap://openldap:389/dc=example,dc=org"
jsonpath "$.order" >= 2
jsonpath "$.userAndGroup.groupObjectClass" == "groupOfUniqueNames"
body not contains "{{ldap_lecture}}"

GET {{base}}/api/v1/security/ldap/servers
HTTP 200
[Asserts]
jsonpath "$.items[-1:].id" includes "{{id}}"

GET {{base}}/api/v1/security/ldap/servers/{{id}}
HTTP 200
[Asserts]
jsonpath "$.authPasswordSet" == true
body not contains "{{ldap_lecture}}"

# Le mot de passe enregistré sert : vérification de la connexion de l'annuaire enregistré, sans le redonner.
POST {{base}}/api/v1/security/ldap/verify-connection
X-XSRF-TOKEN: {{xsrf}}
{"serverId": "{{id}}", "connection": {"name": "{{nom}}", "protocol": "ldap", "host": "openldap", "port": 389, "useTrustStore": false, "searchBase": "dc=example,dc=org", "authScheme": "simple", "saslRealm": null, "authUsername": "cn=readonly,dc=example,dc=org", "connectionTimeoutSeconds": 30, "retryDelaySeconds": 300, "maxIncidents": 3, "authPassword": null}}
HTTP 200
[Asserts]
jsonpath "$.success" == true

POST {{base}}/api/v1/security/ldap/servers
X-XSRF-TOKEN: {{xsrf}}
{"connection": {"name": "{{nom}}", "protocol": "ldap", "host": "openldap", "port": 389, "useTrustStore": false, "searchBase": "dc=example,dc=org", "authScheme": "simple", "saslRealm": null, "authUsername": "cn=readonly,dc=example,dc=org", "connectionTimeoutSeconds": 30, "retryDelaySeconds": 300, "maxIncidents": 3, "authPassword": "{{ldap_lecture}}"}, "userAndGroup": {"userBaseDn": "ou=people", "userSubtree": false, "userObjectClass": "inetOrgPerson", "userLdapFilter": null, "userIdAttribute": "uid", "userRealNameAttribute": "cn", "userEmailAttribute": "mail", "userPasswordAttribute": null, "ldapGroupsAsRoles": true, "groupType": "static", "groupBaseDn": "ou=groups", "groupSubtree": false, "groupObjectClass": "groupOfUniqueNames", "groupIdAttribute": "cn", "groupMemberAttribute": "uniqueMember", "groupMemberFormat": "uid=${username},ou=people,dc=example,dc=org", "userMemberOfAttribute": null}}
HTTP 409

POST {{base}}/api/v1/security/ldap/servers
X-XSRF-TOKEN: {{xsrf}}
{"connection": {"name": "Proof directory without host {{newUuid}}", "protocol": "ldap", "host": "", "port": 389, "useTrustStore": false, "searchBase": "dc=example,dc=org", "authScheme": "simple", "saslRealm": null, "authUsername": "cn=readonly,dc=example,dc=org", "connectionTimeoutSeconds": 30, "retryDelaySeconds": 300, "maxIncidents": 3, "authPassword": "{{ldap_lecture}}"}, "userAndGroup": {"userBaseDn": "ou=people", "userSubtree": false, "userObjectClass": "inetOrgPerson", "userLdapFilter": null, "userIdAttribute": "uid", "userRealNameAttribute": "cn", "userEmailAttribute": "mail", "userPasswordAttribute": null, "ldapGroupsAsRoles": true, "groupType": "static", "groupBaseDn": "ou=groups", "groupSubtree": false, "groupObjectClass": "groupOfUniqueNames", "groupIdAttribute": "cn", "groupMemberAttribute": "uniqueMember", "groupMemberFormat": "uid=${username},ou=people,dc=example,dc=org", "userMemberOfAttribute": null}}
HTTP 400

POST {{base}}/api/v1/session
{"username": "alice", "password": "demo-alice-2026"}
HTTP 200

POST {{base}}/api/v1/security/ldap/servers
X-XSRF-TOKEN: {{xsrf}}
{"connection": {"name": "Proof directory by alice", "protocol": "ldap", "host": "openldap", "port": 389, "useTrustStore": false, "searchBase": "dc=example,dc=org", "authScheme": "simple", "saslRealm": null, "authUsername": "cn=readonly,dc=example,dc=org", "connectionTimeoutSeconds": 30, "retryDelaySeconds": 300, "maxIncidents": 3, "authPassword": "{{ldap_lecture}}"}, "userAndGroup": {"userBaseDn": "ou=people", "userSubtree": false, "userObjectClass": "inetOrgPerson", "userLdapFilter": null, "userIdAttribute": "uid", "userRealNameAttribute": "cn", "userEmailAttribute": "mail", "userPasswordAttribute": null, "ldapGroupsAsRoles": true, "groupType": "static", "groupBaseDn": "ou=groups", "groupSubtree": false, "groupObjectClass": "groupOfUniqueNames", "groupIdAttribute": "cn", "groupMemberAttribute": "uniqueMember", "groupMemberFormat": "uid=${username},ou=people,dc=example,dc=org", "userMemberOfAttribute": null}}
HTTP 403

POST {{base}}/api/v1/session
{"username": "{{utilisateur}}", "password": "{{mot_de_passe}}"}
HTTP 200
[Asserts]
jsonpath "$.authenticated" == true

GET {{base}}/api/v1/security/ldap/servers
HTTP 200
[Asserts]
jsonpath "$.items[?(@.name=='Proof directory by alice')]" count == 0

DELETE {{base}}/api/v1/security/ldap/servers/{{id}}
X-XSRF-TOKEN: {{xsrf}}
HTTP 204
