# F-SECURITE-036 : supprimer un annuaire (RG-SECURITE-112) : alice (sans ldap:delete) : 403, l'annuaire reste ; supprimé :
# 204, plus lisible (404), plus dans la liste, l'ordre des autres renuméroté à partir de 1 ; une seconde fois : 404.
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

POST {{base}}/api/v1/session
{"username": "alice", "password": "demo-alice-2026"}
HTTP 200

DELETE {{base}}/api/v1/security/ldap/servers/{{id}}
X-XSRF-TOKEN: {{xsrf}}
HTTP 403

POST {{base}}/api/v1/session
{"username": "{{utilisateur}}", "password": "{{mot_de_passe}}"}
HTTP 200
[Asserts]
jsonpath "$.authenticated" == true

GET {{base}}/api/v1/security/ldap/servers/{{id}}
HTTP 200

DELETE {{base}}/api/v1/security/ldap/servers/{{id}}
X-XSRF-TOKEN: {{xsrf}}
HTTP 204

GET {{base}}/api/v1/security/ldap/servers/{{id}}
HTTP 404

GET {{base}}/api/v1/security/ldap/servers
HTTP 200
[Asserts]
jsonpath "$.items[?(@.id=='{{id}}')]" count == 0
jsonpath "$.items[0].order" == 1

DELETE {{base}}/api/v1/security/ldap/servers/{{id}}
X-XSRF-TOKEN: {{xsrf}}
HTTP 404
