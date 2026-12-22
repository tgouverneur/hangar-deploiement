# F-SECURITE-058 OAuth 2.0 (RG-SECURITE-120, RG-SOCLE-099 ; cas C98, Q-TRV-004) : réglages de la démonstration (Keycloak de la
# pile) lus ; le secret client n'est jamais rendu (clientSecretSet seulement). Visiteur 401, alice (sans la permission
# totale) 403. Adresse JWKS en ftp:// : 400 value.url.invalid ; adresse IPv6 entre crochets : acceptée ; puis les réglages
# d'avant remis, secret client gardé sans être redonné. Champ obligatoire absent, algorithme inconnu : 400.
# Jeton anti-CSRF : le cookie XSRF-TOKEN n'est posé qu'une fois par visiteur (pas à chaque connexion) : lu au début.
GET {{base}}/api/v1/session
HTTP 200
[Captures]
xsrf: cookie "XSRF-TOKEN"

GET {{base}}/api/v1/security/oauth2
HTTP 401

GET {{base}}/api/v1/session
HTTP 200

POST {{base}}/api/v1/session
{"username": "alice", "password": "demo-alice-2026"}
HTTP 200

GET {{base}}/api/v1/security/oauth2
HTTP 403

PUT {{base}}/api/v1/security/oauth2
X-XSRF-TOKEN: {{xsrf}}
{"clientId": "hangar"}
HTTP 403

POST {{base}}/api/v1/session
{"username": "{{utilisateur}}", "password": "{{mot_de_passe}}"}
HTTP 200

GET {{base}}/api/v1/security/oauth2
HTTP 200
[Captures]
auth: jsonpath "$.authorizationUrl"
logout: jsonpath "$.logoutUrl"
token: jsonpath "$.tokenUrl"
jwks: jsonpath "$.jwksUrl"
[Asserts]
jsonpath "$.clientId" == "hangar"
jsonpath "$.clientSecret" == null
jsonpath "$.clientSecretSet" == true
jsonpath "$.authorizationUrl" endsWith "/realms/hangar/protocol/openid-connect/auth"
jsonpath "$.jwksUrl" endsWith "/realms/hangar/protocol/openid-connect/certs"
jsonpath "$.jwsAlgorithm" == "RS256"
jsonpath "$.usernameClaim" == "preferred_username"
body not contains "essai-local-keycloak-client"

# C98 : ftp:// refusé.
PUT {{base}}/api/v1/security/oauth2
X-XSRF-TOKEN: {{xsrf}}
{"clientId": "hangar", "clientSecret": null, "authorizationUrl": "{{auth}}", "logoutUrl": "{{logout}}", "tokenUrl": "{{token}}", "jwksUrl": "ftp://sso.example.org/certs", "jwsAlgorithm": "RS256", "usernameClaim": "preferred_username", "firstNameClaim": "given_name", "lastNameClaim": "family_name", "emailClaim": "email", "groupsClaim": "groups", "exactMatchClaims": null, "authorizationParameters": null, "tokenRequestParameters": null}
HTTP 400
[Asserts]
jsonpath "$.code" == "request.invalid"
jsonpath "$.errors" count == 1
jsonpath "$.errors[0].field" == "jwksUrl"
jsonpath "$.errors[0].code" == "value.url.invalid"
jsonpath "$.errors[0].message" == "Enter a web address such as https://repo.example.org"

# Rien n'a changé.
GET {{base}}/api/v1/security/oauth2
HTTP 200
[Asserts]
jsonpath "$.jwksUrl" == "{{jwks}}"

# C98 : IPv6 entre crochets, avec port : acceptée.
PUT {{base}}/api/v1/security/oauth2
X-XSRF-TOKEN: {{xsrf}}
{"clientId": "hangar", "clientSecret": null, "authorizationUrl": "{{auth}}", "logoutUrl": "{{logout}}", "tokenUrl": "{{token}}", "jwksUrl": "https://[2001:db8::5]:8443/realms/demo/certs", "jwsAlgorithm": "RS256", "usernameClaim": "preferred_username", "firstNameClaim": "given_name", "lastNameClaim": "family_name", "emailClaim": "email", "groupsClaim": "groups", "exactMatchClaims": null, "authorizationParameters": null, "tokenRequestParameters": null}
HTTP 200
[Asserts]
jsonpath "$.jwksUrl" == "https://[2001:db8::5]:8443/realms/demo/certs"
jsonpath "$.clientSecretSet" == true

# Réglages d'avant remis (secret gardé sans être redonné).
PUT {{base}}/api/v1/security/oauth2
X-XSRF-TOKEN: {{xsrf}}
{"clientId": "hangar", "clientSecret": null, "authorizationUrl": "{{auth}}", "logoutUrl": "{{logout}}", "tokenUrl": "{{token}}", "jwksUrl": "{{jwks}}", "jwsAlgorithm": "RS256", "usernameClaim": "preferred_username", "firstNameClaim": "given_name", "lastNameClaim": "family_name", "emailClaim": "email", "groupsClaim": "groups", "exactMatchClaims": null, "authorizationParameters": null, "tokenRequestParameters": null}
HTTP 200
[Asserts]
jsonpath "$.jwksUrl" == "{{jwks}}"
jsonpath "$.clientSecretSet" == true

# Champs obligatoires et algorithme.
PUT {{base}}/api/v1/security/oauth2
X-XSRF-TOKEN: {{xsrf}}
{"clientId": " ", "clientSecret": null, "authorizationUrl": "{{auth}}", "logoutUrl": "{{logout}}", "tokenUrl": "{{token}}", "jwksUrl": "{{jwks}}", "jwsAlgorithm": "XX999", "usernameClaim": "preferred_username", "firstNameClaim": null, "lastNameClaim": null, "emailClaim": null, "groupsClaim": null, "exactMatchClaims": null, "authorizationParameters": null, "tokenRequestParameters": null}
HTTP 400
[Asserts]
jsonpath "$.errors[?(@.field=='clientId')].code" nth 0 == "value.required"
jsonpath "$.errors[?(@.field=='jwsAlgorithm')].code" nth 0 == "securite.oauth2.jws-algorithm.unknown"

GET {{base}}/api/v1/security/oauth2
HTTP 200
[Asserts]
jsonpath "$.clientId" == "hangar"
jsonpath "$.jwksUrl" == "{{jwks}}"
jsonpath "$.firstNameClaim" == "given_name"
