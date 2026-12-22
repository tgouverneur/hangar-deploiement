# F-COQUILLE-033 : certificat d'un serveur distant lu sur le serveur TLS d'essai de la pile (Q-COQUILLE-009, [serveur-tls]) ;
# port par défaut (RG-COQUILLE-086, Q-COQUILLE-006, cas C70) : `ldaps://serveur-tls` sans port est lu sur 636 (unité « LDAPS »
# du certificat généré pour ce port), `https://serveur-tls` et `serveur-tls` seul sur 443 (unité « HTTPS ») ; un port écrit
# l'emporte. Lecture seule : rien n'est ajouté au magasin ici (l'approbation et le retrait sont joués à l'écran, ecran.spec.ts).
POST {{base}}/api/v1/session
{"username": "{{utilisateur}}", "password": "{{mot_de_passe}}"}
HTTP 200
[Captures]
xsrf: cookie "XSRF-TOKEN"

# C70 : ldaps sans port → 636.
POST {{base}}/api/v1/security/certificates/preview-server
X-XSRF-TOKEN: {{xsrf}}
{"host": "ldaps://serveur-tls"}
HTTP 200
[Captures]
fp_ldaps: jsonpath "$.fingerprint"
[Asserts]
jsonpath "$.subject.commonName" == "serveur-tls"
jsonpath "$.subject.organization" == "Hangar essai"
jsonpath "$.subject.organizationalUnit" == "LDAPS"
jsonpath "$.issuer.commonName" == "serveur-tls"
jsonpath "$.issuer.organizationalUnit" == "LDAPS"
jsonpath "$.fingerprint" isString
jsonpath "$.issuedOn" isString
jsonpath "$.expiresOn" isString
jsonpath "$.pem" startsWith "-----BEGIN CERTIFICATE-----"
jsonpath "$.alreadyTrusted" isBoolean

# https sans port → 443, un autre certificat.
POST {{base}}/api/v1/security/certificates/preview-server
X-XSRF-TOKEN: {{xsrf}}
{"host": "https://serveur-tls"}
HTTP 200
[Captures]
fp_https: jsonpath "$.fingerprint"
[Asserts]
jsonpath "$.subject.commonName" == "serveur-tls"
jsonpath "$.subject.organization" == "Hangar essai"
jsonpath "$.subject.organizationalUnit" == "HTTPS"
jsonpath "$.fingerprint" != "{{fp_ldaps}}"

# Hôte seul → 443 ; même certificat que https://serveur-tls.
POST {{base}}/api/v1/security/certificates/preview-server
X-XSRF-TOKEN: {{xsrf}}
{"host": "serveur-tls"}
HTTP 200
[Asserts]
jsonpath "$.subject.organizationalUnit" == "HTTPS"
jsonpath "$.fingerprint" == "{{fp_https}}"

# Port donné à part : 636 → le certificat LDAPS, comme l'envoie la fenêtre pour une adresse ldaps sans port.
POST {{base}}/api/v1/security/certificates/preview-server
X-XSRF-TOKEN: {{xsrf}}
{"host": "ldaps://serveur-tls", "port": 636}
HTTP 200
[Asserts]
jsonpath "$.subject.organizationalUnit" == "LDAPS"
jsonpath "$.fingerprint" == "{{fp_ldaps}}"

# Un port écrit dans l'adresse l'emporte : ldaps://serveur-tls:443 lit le certificat HTTPS.
POST {{base}}/api/v1/security/certificates/preview-server
X-XSRF-TOKEN: {{xsrf}}
{"host": "ldaps://serveur-tls:443"}
HTTP 200
[Asserts]
jsonpath "$.subject.organizationalUnit" == "HTTPS"
jsonpath "$.fingerprint" == "{{fp_https}}"
