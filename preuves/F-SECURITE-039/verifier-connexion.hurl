# F-SECURITE-039 : vérifier la connexion d'un annuaire (RG-SECURITE-113) contre l'OpenLDAP de la pile : annuaire de la
# démonstration, mot de passe enregistré (non redonné) : réussi ; mauvais mot de passe : refus « bad-credentials » ; port
# fermé : « unreachable » ; base de recherche absente : échec. Rien n'est enregistré. alice : 403.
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

POST {{base}}/api/v1/security/ldap/verify-connection
X-XSRF-TOKEN: {{xsrf}}
{"serverId": "{{demo}}", "connection": {"name": "Demo directory", "protocol": "ldap", "host": "openldap", "port": 389, "useTrustStore": false, "searchBase": "dc=example,dc=org", "authScheme": "simple", "saslRealm": null, "authUsername": "cn=readonly,dc=example,dc=org", "connectionTimeoutSeconds": 30, "retryDelaySeconds": 300, "maxIncidents": 3, "authPassword": null}}
HTTP 200
[Asserts]
jsonpath "$.success" == true
jsonpath "$.reason" == null
jsonpath "$.message" contains "ldap://openldap:389/dc=example,dc=org"

POST {{base}}/api/v1/security/ldap/verify-connection
X-XSRF-TOKEN: {{xsrf}}
{"serverId": null, "connection": {"name": "Proof directory", "protocol": "ldap", "host": "openldap", "port": 389, "useTrustStore": false, "searchBase": "dc=example,dc=org", "authScheme": "simple", "saslRealm": null, "authUsername": "cn=readonly,dc=example,dc=org", "connectionTimeoutSeconds": 30, "retryDelaySeconds": 300, "maxIncidents": 3, "authPassword": "faux-mot-de-passe-de-preuve"}}
HTTP 200
[Asserts]
jsonpath "$.success" == false
jsonpath "$.reason" == "bad-credentials"

POST {{base}}/api/v1/security/ldap/verify-connection
X-XSRF-TOKEN: {{xsrf}}
{"serverId": null, "connection": {"name": "Proof directory", "protocol": "ldap", "host": "openldap", "port": 1, "useTrustStore": false, "searchBase": "dc=example,dc=org", "authScheme": "simple", "saslRealm": null, "authUsername": "cn=readonly,dc=example,dc=org", "connectionTimeoutSeconds": 30, "retryDelaySeconds": 300, "maxIncidents": 3, "authPassword": "{{ldap_lecture}}"}}
HTTP 200
[Asserts]
jsonpath "$.success" == false
jsonpath "$.reason" == "unreachable"

POST {{base}}/api/v1/security/ldap/verify-connection
X-XSRF-TOKEN: {{xsrf}}
{"serverId": null, "connection": {"name": "Proof directory", "protocol": "ldap", "host": "openldap", "port": 389, "useTrustStore": false, "searchBase": "dc=absent,dc=example,dc=org", "authScheme": "simple", "saslRealm": null, "authUsername": "cn=readonly,dc=example,dc=org", "connectionTimeoutSeconds": 30, "retryDelaySeconds": 300, "maxIncidents": 3, "authPassword": "{{ldap_lecture}}"}}
HTTP 200
[Asserts]
jsonpath "$.success" == false

GET {{base}}/api/v1/security/ldap/servers/{{demo}}
HTTP 200
[Asserts]
jsonpath "$.connection.port" == 389

POST {{base}}/api/v1/session
{"username": "alice", "password": "demo-alice-2026"}
HTTP 200

POST {{base}}/api/v1/security/ldap/verify-connection
X-XSRF-TOKEN: {{xsrf}}
{"serverId": "{{demo}}", "connection": {"name": "Demo directory", "protocol": "ldap", "host": "openldap", "port": 389, "useTrustStore": false, "searchBase": "dc=example,dc=org", "authScheme": "simple", "saslRealm": null, "authUsername": "cn=readonly,dc=example,dc=org", "connectionTimeoutSeconds": 30, "retryDelaySeconds": 300, "maxIncidents": 3, "authPassword": null}}
HTTP 403
