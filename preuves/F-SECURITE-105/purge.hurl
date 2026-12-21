# F-SECURITE-105 : tâche « Delete API keys of removed users » (api-keys.purge, RG-SECURITE-129). ldapuser et ldapdan font
# « npm login » (une clé chacun). ldapdan est retiré de l'annuaire vu par Hangar (filtre « (uid=ldapuser) » posé sur
# l'annuaire de la démonstration) ; la tâche, créée et lancée, réussit ; le filtre est retiré : la clé de ldapdan a été
# supprimée (401), celle de ldapuser, toujours dans l'annuaire, est gardée (200). alice ne peut pas créer la tâche (403).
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

PUT {{base}}/repository/npm-hosted-ex/-/user/org.couchdb.user:ldapdan
{"_id": "org.couchdb.user:ldapdan", "name": "ldapdan", "password": "{{ldap_mot_de_passe}}", "type": "user", "roles": []}
HTTP 201
[Captures]
cle_dan: jsonpath "$.token"

PUT {{base}}/repository/npm-hosted-ex/-/user/org.couchdb.user:ldapuser
{"_id": "org.couchdb.user:ldapuser", "name": "ldapuser", "password": "{{ldap_mot_de_passe}}", "type": "user", "roles": []}
HTTP 201
[Captures]
cle_user: jsonpath "$.token"

PUT {{base}}/api/v1/security/ldap/servers/{{demo}}
X-XSRF-TOKEN: {{xsrf}}
{"connection": {"name": "Demo directory", "protocol": "ldap", "host": "openldap", "port": 389, "useTrustStore": false, "searchBase": "dc=example,dc=org", "authScheme": "simple", "saslRealm": null, "authUsername": "cn=readonly,dc=example,dc=org", "connectionTimeoutSeconds": 30, "retryDelaySeconds": 300, "maxIncidents": 3, "authPassword": null}, "userAndGroup": {"userBaseDn": "ou=people", "userSubtree": false, "userObjectClass": "inetOrgPerson", "userLdapFilter": "(uid=ldapuser)", "userIdAttribute": "uid", "userRealNameAttribute": "cn", "userEmailAttribute": "mail", "userPasswordAttribute": null, "ldapGroupsAsRoles": true, "groupType": "static", "groupBaseDn": "ou=groups", "groupSubtree": false, "groupObjectClass": "groupOfUniqueNames", "groupIdAttribute": "cn", "groupMemberAttribute": "uniqueMember", "groupMemberFormat": "uid=${username},ou=people,dc=example,dc=org", "userMemberOfAttribute": null}}
HTTP 200
[Asserts]
jsonpath "$.userAndGroup.userLdapFilter" == "(uid=ldapuser)"

POST {{base}}/api/v1/tasks
X-XSRF-TOKEN: {{xsrf}}
{"kind": "api-keys.purge", "name": "Preuve {{newUuid}}", "enabled": true, "notifyOn": "failure", "properties": {}, "frequency": {"kind": "on-demand"}}
HTTP 201
[Captures]
t: jsonpath "$.id"

POST {{base}}/api/v1/tasks/{{t}}/run
X-XSRF-TOKEN: {{xsrf}}
HTTP 200

GET {{base}}/api/v1/tasks/{{t}}
[Options]
retry: 60
retry-interval: 500
HTTP 200
[Asserts]
jsonpath "$.lastRun.outcome" == "succeeded"

PUT {{base}}/api/v1/security/ldap/servers/{{demo}}
X-XSRF-TOKEN: {{xsrf}}
{"connection": {"name": "Demo directory", "protocol": "ldap", "host": "openldap", "port": 389, "useTrustStore": false, "searchBase": "dc=example,dc=org", "authScheme": "simple", "saslRealm": null, "authUsername": "cn=readonly,dc=example,dc=org", "connectionTimeoutSeconds": 30, "retryDelaySeconds": 300, "maxIncidents": 3, "authPassword": null}, "userAndGroup": {"userBaseDn": "ou=people", "userSubtree": false, "userObjectClass": "inetOrgPerson", "userLdapFilter": null, "userIdAttribute": "uid", "userRealNameAttribute": "cn", "userEmailAttribute": "mail", "userPasswordAttribute": null, "ldapGroupsAsRoles": true, "groupType": "static", "groupBaseDn": "ou=groups", "groupSubtree": false, "groupObjectClass": "groupOfUniqueNames", "groupIdAttribute": "cn", "groupMemberAttribute": "uniqueMember", "groupMemberFormat": "uid=${username},ou=people,dc=example,dc=org", "userMemberOfAttribute": null}}
HTTP 200
[Asserts]
jsonpath "$.userAndGroup.userLdapFilter" == null

GET {{base}}/repository/npm-hosted-ex/-/whoami
Authorization: Bearer {{cle_dan}}
HTTP 401

GET {{base}}/repository/npm-hosted-ex/-/whoami
Authorization: Bearer {{cle_user}}
HTTP 200
[Asserts]
jsonpath "$.username" == "ldapuser"

DELETE {{base}}/repository/npm-hosted-ex/-/user/token/{{cle_user}}
Authorization: Bearer {{cle_user}}
HTTP 200

DELETE {{base}}/api/v1/tasks/{{t}}
X-XSRF-TOKEN: {{xsrf}}
HTTP 204

POST {{base}}/api/v1/session
{"username": "alice", "password": "demo-alice-2026"}
HTTP 200

POST {{base}}/api/v1/tasks
X-XSRF-TOKEN: {{xsrf}}
{"kind": "api-keys.purge", "name": "Preuve alice {{newUuid}}", "enabled": true, "notifyOn": "failure", "properties": {}, "frequency": {"kind": "on-demand"}}
HTTP 403
