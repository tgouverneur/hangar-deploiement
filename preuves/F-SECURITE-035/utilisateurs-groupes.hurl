# F-SECURITE-035 : réglages « Users and groups » d'un annuaire (RG-SECURITE-110, 111 ; Q-SECURITE-002) : quatre modèles
# servis ; groupes dynamiques (attribut memberOf), sous-arbre et filtre enregistrés et relus ; groupes statiques sans
# classe d'objet : 400. L'annuaire de la preuve est supprimé à la fin.
GET {{base}}/api/v1/session
HTTP 200
[Captures]
xsrf: cookie "XSRF-TOKEN"

POST {{base}}/api/v1/session
{"username": "{{utilisateur}}", "password": "{{mot_de_passe}}"}
HTTP 200
[Asserts]
jsonpath "$.authenticated" == true

GET {{base}}/api/v1/security/ldap/templates
HTTP 200
[Asserts]
jsonpath "$.items" count == 4
jsonpath "$.items[*].userAndGroup.groupType" includes "static"
jsonpath "$.items[*].userAndGroup.groupType" includes "dynamic"

POST {{base}}/api/v1/security/ldap/servers
X-XSRF-TOKEN: {{xsrf}}
{"connection": {"name": "Proof directory {{newUuid}}", "protocol": "ldap", "host": "openldap", "port": 389, "useTrustStore": false, "searchBase": "dc=example,dc=org", "authScheme": "simple", "saslRealm": null, "authUsername": "cn=readonly,dc=example,dc=org", "connectionTimeoutSeconds": 30, "retryDelaySeconds": 300, "maxIncidents": 3, "authPassword": "{{ldap_lecture}}"}, "userAndGroup": {"userBaseDn": "ou=people", "userSubtree": false, "userObjectClass": "inetOrgPerson", "userLdapFilter": null, "userIdAttribute": "uid", "userRealNameAttribute": "cn", "userEmailAttribute": "mail", "userPasswordAttribute": null, "ldapGroupsAsRoles": true, "groupType": "static", "groupBaseDn": "ou=groups", "groupSubtree": false, "groupObjectClass": "groupOfUniqueNames", "groupIdAttribute": "cn", "groupMemberAttribute": "uniqueMember", "groupMemberFormat": "uid=${username},ou=people,dc=example,dc=org", "userMemberOfAttribute": null}}
HTTP 201
[Captures]
id: jsonpath "$.id"
nom: jsonpath "$.connection.name"

PUT {{base}}/api/v1/security/ldap/servers/{{id}}
X-XSRF-TOKEN: {{xsrf}}
{"connection": {"name": "{{nom}}", "protocol": "ldap", "host": "openldap", "port": 389, "useTrustStore": false, "searchBase": "dc=example,dc=org", "authScheme": "simple", "saslRealm": null, "authUsername": "cn=readonly,dc=example,dc=org", "connectionTimeoutSeconds": 30, "retryDelaySeconds": 300, "maxIncidents": 3, "authPassword": null}, "userAndGroup": {"userBaseDn": "ou=people", "userSubtree": true, "userObjectClass": "inetOrgPerson", "userLdapFilter": "(mail=*@example.org)", "userIdAttribute": "uid", "userRealNameAttribute": "cn", "userEmailAttribute": "mail", "userPasswordAttribute": null, "ldapGroupsAsRoles": true, "groupType": "dynamic", "groupBaseDn": "ou=groups", "groupSubtree": false, "groupObjectClass": "groupOfUniqueNames", "groupIdAttribute": "cn", "groupMemberAttribute": "uniqueMember", "groupMemberFormat": "uid=${username},ou=people,dc=example,dc=org", "userMemberOfAttribute": "memberOf"}}
HTTP 200
[Asserts]
jsonpath "$.userAndGroup.groupType" == "dynamic"
jsonpath "$.userAndGroup.userMemberOfAttribute" == "memberOf"
jsonpath "$.userAndGroup.userSubtree" == true
jsonpath "$.userAndGroup.userLdapFilter" == "(mail=*@example.org)"

GET {{base}}/api/v1/security/ldap/servers/{{id}}
HTTP 200
[Asserts]
jsonpath "$.userAndGroup.groupType" == "dynamic"
jsonpath "$.userAndGroup.userMemberOfAttribute" == "memberOf"

PUT {{base}}/api/v1/security/ldap/servers/{{id}}
X-XSRF-TOKEN: {{xsrf}}
{"connection": {"name": "{{nom}}", "protocol": "ldap", "host": "openldap", "port": 389, "useTrustStore": false, "searchBase": "dc=example,dc=org", "authScheme": "simple", "saslRealm": null, "authUsername": "cn=readonly,dc=example,dc=org", "connectionTimeoutSeconds": 30, "retryDelaySeconds": 300, "maxIncidents": 3, "authPassword": null}, "userAndGroup": {"userBaseDn": "ou=people", "userSubtree": false, "userObjectClass": "inetOrgPerson", "userLdapFilter": null, "userIdAttribute": "uid", "userRealNameAttribute": "cn", "userEmailAttribute": "mail", "userPasswordAttribute": null, "ldapGroupsAsRoles": true, "groupType": "static", "groupBaseDn": "ou=groups", "groupSubtree": false, "groupObjectClass": null, "groupIdAttribute": "cn", "groupMemberAttribute": "uniqueMember", "groupMemberFormat": "uid=${username},ou=people,dc=example,dc=org", "userMemberOfAttribute": null}}
HTTP 400

GET {{base}}/api/v1/security/ldap/servers/{{id}}
HTTP 200
[Asserts]
jsonpath "$.userAndGroup.groupType" == "dynamic"

DELETE {{base}}/api/v1/security/ldap/servers/{{id}}
X-XSRF-TOKEN: {{xsrf}}
HTTP 204
