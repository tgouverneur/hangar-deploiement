# F-SECURITE-028 : case « Trust the certificates added in Hangar » (useTrustStore, RG-SECURITE-103, RG-DEPOTS-102) contre le
# serveur TLS d'essai de la pile (serveur-tls, Q-COQUILLE-009 : certificats autosignés, inconnus de la JVM).
# - annuaire en ldaps://serveur-tls:636 (relayé à l'OpenLDAP de la pile) : case décochée, refusé ; case cochée sans le
#   certificat dans le magasin, refusé ; certificat LDAPS approuvé : case cochée, joint (les deux instances, en 5 s) ; case
#   décochée, toujours refusé (le magasin de Hangar ne sert qu'avec la case) ;
# - dépôt proxy raw vers https://serveur-tls/ : case décochée, la lecture échoue (pas de faux succès) ; case cochée et
#   certificat HTTPS approuvé : le fichier distant est servi.
# Certificats retirés et dépôts supprimés à la fin : état de la pile remis.
POST {{base}}/api/v1/session
{"username": "{{utilisateur}}", "password": "{{mot_de_passe}}"}
HTTP 200
[Captures]
xsrf: cookie "XSRF-TOKEN"
[Asserts]
jsonpath "$.authenticated" == true

POST {{base}}/api/v1/security/certificates/preview-server
X-XSRF-TOKEN: {{xsrf}}
{"host": "ldaps://serveur-tls"}
HTTP 200
[Captures]
id_ldaps: jsonpath "$.id"
pem_ldaps: jsonpath "$.pem"
[Asserts]
jsonpath "$.subject.organizationalUnit" == "LDAPS"

POST {{base}}/api/v1/security/certificates/preview-server
X-XSRF-TOKEN: {{xsrf}}
{"host": "https://serveur-tls"}
HTTP 200
[Captures]
id_https: jsonpath "$.id"
pem_https: jsonpath "$.pem"
[Asserts]
jsonpath "$.subject.organizationalUnit" == "HTTPS"

# Restes d'une passe interrompue : retirés s'ils sont là.
DELETE {{base}}/api/v1/security/certificates/{{id_ldaps}}
X-XSRF-TOKEN: {{xsrf}}
HTTP *
[Asserts]
status >= 204
status <= 404

DELETE {{base}}/api/v1/security/certificates/{{id_https}}
X-XSRF-TOKEN: {{xsrf}}
HTTP *
[Asserts]
status >= 204
status <= 404

# ---- annuaire ldaps ----
POST {{base}}/api/v1/security/ldap/verify-connection
X-XSRF-TOKEN: {{xsrf}}
[Options]
retry: 10
retry-interval: 1000
{"serverId": null, "connection": {"name": "Proof directory", "protocol": "ldaps", "host": "serveur-tls", "port": 636, "useTrustStore": false, "searchBase": "dc=example,dc=org", "authScheme": "simple", "saslRealm": null, "authUsername": "cn=readonly,dc=example,dc=org", "connectionTimeoutSeconds": 10, "retryDelaySeconds": 300, "maxIncidents": 3, "authPassword": "{{ldap_lecture}}"}}
HTTP 200
[Asserts]
jsonpath "$.success" == false

POST {{base}}/api/v1/security/ldap/verify-connection
X-XSRF-TOKEN: {{xsrf}}
[Options]
retry: 10
retry-interval: 1000
{"serverId": null, "connection": {"name": "Proof directory", "protocol": "ldaps", "host": "serveur-tls", "port": 636, "useTrustStore": true, "searchBase": "dc=example,dc=org", "authScheme": "simple", "saslRealm": null, "authUsername": "cn=readonly,dc=example,dc=org", "connectionTimeoutSeconds": 10, "retryDelaySeconds": 300, "maxIncidents": 3, "authPassword": "{{ldap_lecture}}"}}
HTTP 200
[Asserts]
jsonpath "$.success" == false

POST {{base}}/api/v1/security/certificates
X-XSRF-TOKEN: {{xsrf}}
{"pem": "{{pem_ldaps}}"}
HTTP 201

# Deux fois de suite (répartiteur sans affinité : une instance puis l'autre), chacune en 5 s au plus après l'ajout.
POST {{base}}/api/v1/security/ldap/verify-connection
X-XSRF-TOKEN: {{xsrf}}
[Options]
retry: 10
retry-interval: 1000
{"serverId": null, "connection": {"name": "Proof directory", "protocol": "ldaps", "host": "serveur-tls", "port": 636, "useTrustStore": true, "searchBase": "dc=example,dc=org", "authScheme": "simple", "saslRealm": null, "authUsername": "cn=readonly,dc=example,dc=org", "connectionTimeoutSeconds": 10, "retryDelaySeconds": 300, "maxIncidents": 3, "authPassword": "{{ldap_lecture}}"}}
HTTP 200
[Asserts]
jsonpath "$.success" == true
jsonpath "$.message" contains "ldaps://serveur-tls:636/dc=example,dc=org"

POST {{base}}/api/v1/security/ldap/verify-connection
X-XSRF-TOKEN: {{xsrf}}
[Options]
retry: 10
retry-interval: 1000
{"serverId": null, "connection": {"name": "Proof directory", "protocol": "ldaps", "host": "serveur-tls", "port": 636, "useTrustStore": true, "searchBase": "dc=example,dc=org", "authScheme": "simple", "saslRealm": null, "authUsername": "cn=readonly,dc=example,dc=org", "connectionTimeoutSeconds": 10, "retryDelaySeconds": 300, "maxIncidents": 3, "authPassword": "{{ldap_lecture}}"}}
HTTP 200
[Asserts]
jsonpath "$.success" == true

POST {{base}}/api/v1/security/ldap/verify-connection
X-XSRF-TOKEN: {{xsrf}}
{"serverId": null, "connection": {"name": "Proof directory", "protocol": "ldaps", "host": "serveur-tls", "port": 636, "useTrustStore": false, "searchBase": "dc=example,dc=org", "authScheme": "simple", "saslRealm": null, "authUsername": "cn=readonly,dc=example,dc=org", "connectionTimeoutSeconds": 10, "retryDelaySeconds": 300, "maxIncidents": 3, "authPassword": "{{ldap_lecture}}"}}
HTTP 200
[Asserts]
jsonpath "$.success" == false

POST {{base}}/api/v1/security/ldap/verify-connection
X-XSRF-TOKEN: {{xsrf}}
{"serverId": null, "connection": {"name": "Proof directory", "protocol": "ldaps", "host": "serveur-tls", "port": 636, "useTrustStore": false, "searchBase": "dc=example,dc=org", "authScheme": "simple", "saslRealm": null, "authUsername": "cn=readonly,dc=example,dc=org", "connectionTimeoutSeconds": 10, "retryDelaySeconds": 300, "maxIncidents": 3, "authPassword": "{{ldap_lecture}}"}}
HTTP 200
[Asserts]
jsonpath "$.success" == false

# ---- dépôt proxy https ----
POST {{base}}/api/v1/security/certificates
X-XSRF-TOKEN: {{xsrf}}
{"pem": "{{pem_https}}"}
HTTP 201

POST {{base}}/api/v1/repositories
X-XSRF-TOKEN: {{xsrf}}
{"name": "preuve-f28-sans-{{newUuid}}", "format": "raw", "kind": "proxy", "online": true, "storage": {"name": "default", "checkContentType": false}, "raw": {"contentDisposition": "INLINE"}, "proxy": {"remoteUrl": "https://serveur-tls/", "componentMaxAgeMinutes": 1440, "metadataMaxAgeMinutes": 1440}, "negativeCache": {"enabled": false, "ttlMinutes": 1440}, "httpClient": {"blocked": false, "autoBlock": false, "connection": {"userAgentSuffix": null, "retries": 0, "timeoutSeconds": 10, "circularRedirects": false, "cookies": false, "useTrustStore": false}, "authentication": null}}
HTTP 201
[Captures]
sans: jsonpath "$.name"

POST {{base}}/api/v1/repositories
X-XSRF-TOKEN: {{xsrf}}
{"name": "preuve-f28-avec-{{newUuid}}", "format": "raw", "kind": "proxy", "online": true, "storage": {"name": "default", "checkContentType": false}, "raw": {"contentDisposition": "INLINE"}, "proxy": {"remoteUrl": "https://serveur-tls/", "componentMaxAgeMinutes": 1440, "metadataMaxAgeMinutes": 1440}, "negativeCache": {"enabled": false, "ttlMinutes": 1440}, "httpClient": {"blocked": false, "autoBlock": false, "connection": {"userAgentSuffix": null, "retries": 0, "timeoutSeconds": 10, "circularRedirects": false, "cookies": false, "useTrustStore": true}, "authentication": null}}
HTTP 201
[Captures]
avec: jsonpath "$.name"

GET {{base}}/repository/{{sans}}/preuve-sans.txt
[BasicAuth]
{{utilisateur}}: {{mot_de_passe}}
[Options]
retry: 10
retry-interval: 500
HTTP *
[Asserts]
status != 200
body not contains "serveur TLS d'essai"

GET {{base}}/repository/{{avec}}/preuve-avec-1.txt
[BasicAuth]
{{utilisateur}}: {{mot_de_passe}}
[Options]
retry: 10
retry-interval: 1000
HTTP 200
[Asserts]
body contains "serveur TLS d'essai de la pile Hangar"

GET {{base}}/repository/{{avec}}/preuve-avec-2.txt
[BasicAuth]
{{utilisateur}}: {{mot_de_passe}}
[Options]
retry: 10
retry-interval: 1000
HTTP 200
[Asserts]
body contains "serveur TLS d'essai de la pile Hangar"

DELETE {{base}}/api/v1/repositories/{{sans}}
X-XSRF-TOKEN: {{xsrf}}
HTTP 204

DELETE {{base}}/api/v1/repositories/{{avec}}
X-XSRF-TOKEN: {{xsrf}}
HTTP 204

DELETE {{base}}/api/v1/security/certificates/{{id_ldaps}}
X-XSRF-TOKEN: {{xsrf}}
HTTP 204

DELETE {{base}}/api/v1/security/certificates/{{id_https}}
X-XSRF-TOKEN: {{xsrf}}
HTTP 204
