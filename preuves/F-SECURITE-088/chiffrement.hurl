# F-SECURITE-088 (RG-SECURITE-122, 123, 097) : les secrets enregistrés (mot de passe de lecture de l'annuaire de la
# démonstration, secret client OAuth 2.0) sont chiffrés avec la clé active du fichier de clés de la pile et relus par toute
# instance : la vérification de l'annuaire avec le mot de passe enregistré (non redonné) réussit, deux fois (répartiteur sans
# affinité) ; aucune réponse ne rend un secret. Clé absente du fichier de clés : 400, rien n'est soumis.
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
body not contains "{{ldap_lecture}}"

GET {{base}}/api/v1/security/ldap/servers/{{demo}}
HTTP 200
[Asserts]
jsonpath "$.connection.authUsername" == "cn=readonly,dc=example,dc=org"
body not contains "{{ldap_lecture}}"

POST {{base}}/api/v1/security/ldap/verify-connection
X-XSRF-TOKEN: {{xsrf}}
{"serverId": "{{demo}}", "connection": {"name": "Demo directory", "protocol": "ldap", "host": "openldap", "port": 389, "useTrustStore": false, "searchBase": "dc=example,dc=org", "authScheme": "simple", "saslRealm": null, "authUsername": "cn=readonly,dc=example,dc=org", "connectionTimeoutSeconds": 30, "retryDelaySeconds": 300, "maxIncidents": 3, "authPassword": null}}
HTTP 200
[Asserts]
jsonpath "$.success" == true

POST {{base}}/api/v1/security/ldap/verify-connection
X-XSRF-TOKEN: {{xsrf}}
{"serverId": "{{demo}}", "connection": {"name": "Demo directory", "protocol": "ldap", "host": "openldap", "port": 389, "useTrustStore": false, "searchBase": "dc=example,dc=org", "authScheme": "simple", "saslRealm": null, "authUsername": "cn=readonly,dc=example,dc=org", "connectionTimeoutSeconds": 30, "retryDelaySeconds": 300, "maxIncidents": 3, "authPassword": null}}
HTTP 200
[Asserts]
jsonpath "$.success" == true

GET {{base}}/api/v1/security/oauth2
HTTP 200
[Asserts]
jsonpath "$.clientSecret" == null
jsonpath "$.clientSecretSet" == true

POST {{base}}/api/v1/security/secrets/re-encryption
X-XSRF-TOKEN: {{xsrf}}
{"keyId": "k9"}
HTTP 400
[Asserts]
jsonpath "$.errors[0].field" == "keyId"
jsonpath "$.errors[0].code" == "securite.secrets.key-id.unknown"
