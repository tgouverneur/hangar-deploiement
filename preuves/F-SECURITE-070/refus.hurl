# F-SECURITE-070 (RG-SECURITE-124) : sans connexion 401 ; alice (sans la permission totale) 403 ; corps illisible ou clé
# absente du corps 400 ; rien n'est soumis.
POST {{base}}/api/v1/security/secrets/re-encryption
{"keyId": "k2"}
HTTP 401

POST {{base}}/api/v1/session
{"username": "alice", "password": "demo-alice-2026"}
HTTP 200
[Captures]
xsrf: cookie "XSRF-TOKEN"

POST {{base}}/api/v1/security/secrets/re-encryption
X-XSRF-TOKEN: {{xsrf}}
{"keyId": "k2"}
HTTP 403
[Asserts]
jsonpath "$.code" == "auth.forbidden"

POST {{base}}/api/v1/session
{"username": "{{utilisateur}}", "password": "{{mot_de_passe}}"}
HTTP 200
[Captures]
xsrf2: cookie "XSRF-TOKEN"

POST {{base}}/api/v1/security/secrets/re-encryption
X-XSRF-TOKEN: {{xsrf2}}
{"notifyEmail": "pas-un-courriel"}
HTTP 400
[Asserts]
jsonpath "$.code" == "request.invalid"
jsonpath "$.errors[?(@.field=='keyId')].code" nth 0 == "value.required"
jsonpath "$.errors[?(@.field=='notifyEmail')].code" nth 0 == "value.email.invalid"
