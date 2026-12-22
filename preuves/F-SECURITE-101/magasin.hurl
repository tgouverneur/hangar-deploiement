# F-SECURITE-101 (RG-SECURITE-097, 122) : magasin des secrets chiffrés, commun aux modules : les secrets d'ADMIN (mot de passe
# du serveur de courriel, s'il en a un), de SECURITE (mot de passe de lecture de l'annuaire, secret client OAuth 2.0) ne
# sont jamais rendus ; le rechiffrement les compte tous : une fois la clé active appliquée (tâche finie), chaque instance
# dit « All secrets use the same key. » ; le secret de l'annuaire, relu du magasin, sert toujours (vérification réussie).
GET {{base}}/api/v1/session
HTTP 200
[Captures]
xsrf: cookie "XSRF-TOKEN"

POST {{base}}/api/v1/session
{"username": "{{utilisateur}}", "password": "{{mot_de_passe}}"}
HTTP 200

GET {{base}}/api/v1/email
HTTP 200
[Asserts]
jsonpath "$.password" == null

GET {{base}}/api/v1/security/oauth2
HTTP 200
[Asserts]
jsonpath "$.clientSecret" == null
jsonpath "$.clientSecretSet" == true

POST {{base}}/api/v1/security/secrets/re-encryption
X-XSRF-TOKEN: {{xsrf}}
[Options]
retry: 120
retry-interval: 1000
{"keyId": "k1"}
HTTP 202
[Asserts]
jsonpath "$.taskId" matches "^[0-9a-f-]{36}$"

GET {{base}}/api/v1/instances
HTTP 200
[Captures]
i1: jsonpath "$.items[0].id"
i2: jsonpath "$.items[1].id"

GET {{base}}/api/v1/health/{{i1}}
[Options]
retry: 60
retry-interval: 2000
HTTP 200
[Asserts]
jsonpath "$.checks[?(@.name=='Re-encryption')].healthy" nth 0 == true
jsonpath "$.checks[?(@.name=='Re-encryption')].message" nth 0 == "All secrets use the same key."

GET {{base}}/api/v1/health/{{i2}}
[Options]
retry: 60
retry-interval: 2000
HTTP 200
[Asserts]
jsonpath "$.checks[?(@.name=='Re-encryption')].healthy" nth 0 == true
jsonpath "$.checks[?(@.name=='Re-encryption')].message" nth 0 == "All secrets use the same key."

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
