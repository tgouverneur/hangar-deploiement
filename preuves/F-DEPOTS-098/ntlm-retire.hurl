# F-DEPOTS-100, F-DEPOTS-098 (Q-DEPOTS-005, RG-DEPOTS-097, E-DEPOTS-012) : les champs NTLM du mandataire du HTTP sortant sont
# refusés (400 request.malformed) ; les réglages lus n'en montrent aucun et ne changent pas. Vérification rattrapage A, DEPOTS
# (2026-12-20).
POST {{base}}/api/v1/session
{"username": "{{utilisateur}}", "password": "{{mot_de_passe}}"}
HTTP 200
[Captures]
xsrf: cookie "XSRF-TOKEN"

GET {{base}}/api/v1/outbound-http
HTTP 200
[Captures]
avant: body
[Asserts]
body not contains "ntlm"

PUT {{base}}/api/v1/outbound-http
X-XSRF-TOKEN: {{xsrf}}
{"userAgentSuffix": null, "timeoutSeconds": null, "retries": null, "useTrustStore": false, "httpProxy": {"enabled": true, "host": "proxy.example.org", "port": 3128, "authentication": {"username": "lecteur", "password": "preuve-mdp-essai", "ntlmHost": "poste", "ntlmDomain": "EXEMPLE"}}, "httpsProxy": {"enabled": false, "host": null, "port": null, "authentication": null}, "nonProxyHosts": []}
HTTP 400
[Asserts]
jsonpath "$.code" == "request.malformed"

GET {{base}}/api/v1/outbound-http
HTTP 200
[Asserts]
body == {{avant}}
