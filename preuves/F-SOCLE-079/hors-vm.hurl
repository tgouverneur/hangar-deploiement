# F-SOCLE-079 (RG-SOCLE-138) hors mode vm : la pile docker compose ne gère pas le HTTPS ; lire, remplacer et tirer un
# auto-signé répondent 409 https.not-managed avec le message de la règle ; rien n'est écrit. Le mode vm (lire, remplacer,
# auto-signé, contrôles RG-SOCLE-136, fichiers tls/ RG-SOCLE-137, contrôle d'état RG-SOCLE-139) est joué par le scénario
# exigences/X-014/setup-socle.py sur une installation neuve en mode vm.
# Vérification SOCLE X-012 à X-017 (2026-12-22).
POST {{base}}/api/v1/session
{"username": "{{utilisateur}}", "password": "{{mot_de_passe}}"}
HTTP 200
[Captures]
xsrf: cookie "XSRF-TOKEN"

GET {{base}}/api/v1/system/https-certificate
HTTP 409
[Asserts]
jsonpath "$.code" == "https.not-managed"
jsonpath "$.detail" == "Hangar does not manage HTTPS in this installation: it is handled in front of Hangar."

PUT {{base}}/api/v1/system/https-certificate
X-XSRF-TOKEN: {{xsrf}}
{"certificate": "-----BEGIN CERTIFICATE-----\nMIIBexample\n-----END CERTIFICATE-----\n", "privateKey": "-----BEGIN PRIVATE KEY-----\nMIGexample\n-----END PRIVATE KEY-----\n"}
HTTP 409
[Asserts]
jsonpath "$.code" == "https.not-managed"

POST {{base}}/api/v1/system/https-certificate/self-signed
X-XSRF-TOKEN: {{xsrf}}
HTTP 409
[Asserts]
jsonpath "$.code" == "https.not-managed"

DELETE {{base}}/api/v1/session
X-XSRF-TOKEN: {{xsrf}}
HTTP 204
