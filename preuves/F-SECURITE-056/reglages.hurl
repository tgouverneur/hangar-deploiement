# F-SECURITE-056 SAML (RG-SECURITE-119, 121) : réglages de la démonstration (Keycloak de la pile, royaume « hangar ») lus ;
# visiteur 401, alice (sans la permission totale) 403. Métadonnées illisibles, identifiant d'entité qui n'est pas une URI absolue,
# attribut du nom absent, rôle par défaut inconnu : 400, quatre erreurs, rien d'enregistré. Métadonnées de Hangar
# (/saml/metadata) servies à tous. Un seul royaume de connexion unique en usage à la fois : saml et oauth2 ensemble, 400.
# Jeton anti-CSRF : le cookie XSRF-TOKEN n'est posé qu'une fois par visiteur (pas à chaque connexion) : lu au début.
GET {{base}}/api/v1/session
HTTP 200
[Captures]
xsrf: cookie "XSRF-TOKEN"

GET {{base}}/api/v1/security/saml
HTTP 401

GET {{base}}/api/v1/session
HTTP 200

POST {{base}}/api/v1/session
{"username": "alice", "password": "demo-alice-2026"}
HTTP 200

GET {{base}}/api/v1/security/saml
HTTP 403

POST {{base}}/api/v1/session
{"username": "{{utilisateur}}", "password": "{{mot_de_passe}}"}
HTTP 200

GET {{base}}/api/v1/security/saml
HTTP 200
[Asserts]
jsonpath "$.entityId" == "urn:hangar:saml"
jsonpath "$.idpMetadata" contains "EntityDescriptor"
jsonpath "$.idpMetadata" contains "/realms/hangar"
jsonpath "$.usernameAttribute" == "username"
jsonpath "$.groupsAttribute" == "groups"

PUT {{base}}/api/v1/security/saml
X-XSRF-TOKEN: {{xsrf}}
{"idpMetadata": "<pas-des-metadonnees/>", "entityId": "chemin/relatif", "validateResponseSignature": null, "validateAssertionSignature": null, "defaultRole": "role-inconnu-de-preuve", "usernameAttribute": " ", "firstNameAttribute": null, "lastNameAttribute": null, "emailAttribute": null, "groupsAttribute": null}
HTTP 400
[Asserts]
jsonpath "$.code" == "request.invalid"
jsonpath "$.errors" count == 4
jsonpath "$.errors[?(@.field=='idpMetadata')].code" nth 0 == "securite.saml.idp-metadata.invalid"
jsonpath "$.errors[?(@.field=='entityId')].code" nth 0 == "securite.saml.entity-id.uri"
jsonpath "$.errors[?(@.field=='usernameAttribute')].code" nth 0 == "value.required"
jsonpath "$.errors[?(@.field=='defaultRole')].code" nth 0 == "securite.saml.default-role.unknown"

GET {{base}}/api/v1/security/saml
HTTP 200
[Asserts]
jsonpath "$.entityId" == "urn:hangar:saml"
jsonpath "$.usernameAttribute" == "username"

PUT {{base}}/api/v1/security/realms
X-XSRF-TOKEN: {{xsrf}}
{ "active": ["local-authenticating", "saml", "oauth2"] }
HTTP 400
[Asserts]
jsonpath "$.code" == "request.invalid"

GET {{base}}/api/v1/security/realms
HTTP 200
[Asserts]
jsonpath "$.available[?(@.id=='saml')]" count == 1
jsonpath "$.available[?(@.id=='oauth2')]" count == 1
jsonpath "$.active" not includes "saml"

GET {{base}}/saml/metadata
HTTP 200
[Asserts]
header "Content-Type" contains "xml"
body contains "urn:hangar:saml"
body contains "AssertionConsumerService"
