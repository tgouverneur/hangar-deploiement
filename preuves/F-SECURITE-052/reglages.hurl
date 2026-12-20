# F-SECURITE-052 : réglages des jetons utilisateur (RG-SECURITE-115) : durée de 1 à 999 jours ; couper les jetons les retire de
# l'état de l'écran et de « mon jeton » (409) ; les réactiver remet expiration coupée, 30 jours, protection coupée. Remis à
# l'état de la démonstration (actifs, 90 jours) à la fin.
POST {{base}}/api/v1/session
{
  "username": "{{utilisateur}}",
  "password": "{{mot_de_passe}}"
}
HTTP 200
[Captures]
xsrf: cookie "XSRF-TOKEN"
[Asserts]
jsonpath "$.authenticated" == true

GET {{base}}/api/v1/security/user-tokens/settings
HTTP 200
[Asserts]
jsonpath "$.enabled" isBoolean
jsonpath "$.expirationDays" isInteger

PUT {{base}}/api/v1/security/user-tokens/settings
X-XSRF-TOKEN: {{xsrf}}
{ "enabled": true, "protectRepositories": false, "expirationEnabled": true, "expirationDays": 0 }
HTTP 400
[Asserts]
jsonpath "$.errors[0].field" == "expirationDays"

PUT {{base}}/api/v1/security/user-tokens/settings
X-XSRF-TOKEN: {{xsrf}}
{ "enabled": true, "protectRepositories": false, "expirationEnabled": true, "expirationDays": 1000 }
HTTP 400
[Asserts]
jsonpath "$.errors[0].field" == "expirationDays"

PUT {{base}}/api/v1/security/user-tokens/settings
X-XSRF-TOKEN: {{xsrf}}
{ "enabled": true, "protectRepositories": false, "expirationEnabled": true, "expirationDays": 999 }
HTTP 200
[Asserts]
jsonpath "$.expirationDays" == 999

# Coupés : l'écran ne les propose plus, « mon jeton » répond 409.
PUT {{base}}/api/v1/security/user-tokens/settings
X-XSRF-TOKEN: {{xsrf}}
{ "enabled": false, "protectRepositories": false, "expirationEnabled": true, "expirationDays": 999 }
HTTP 200
[Asserts]
jsonpath "$.enabled" == false

GET {{base}}/api/v1/ui/state
[Options]
delay: 5500
HTTP 200
[Asserts]
body contains "\"userTokensEnabled\":false"

GET {{base}}/api/v1/security/account/token
HTTP 409
[Asserts]
jsonpath "$.status" == 409

# Réactivés : valeurs par défaut.
PUT {{base}}/api/v1/security/user-tokens/settings
X-XSRF-TOKEN: {{xsrf}}
{ "enabled": true, "protectRepositories": true, "expirationEnabled": true, "expirationDays": 999 }
HTTP 200
[Asserts]
jsonpath "$.enabled" == true
jsonpath "$.expirationEnabled" == false
jsonpath "$.expirationDays" == 30
jsonpath "$.protectRepositories" == false

GET {{base}}/api/v1/ui/state
[Options]
delay: 5500
HTTP 200
[Asserts]
body contains "\"userTokensEnabled\":true"

PUT {{base}}/api/v1/security/user-tokens/settings
X-XSRF-TOKEN: {{xsrf}}
{ "enabled": true, "protectRepositories": false, "expirationEnabled": true, "expirationDays": 90 }
HTTP 200
[Asserts]
jsonpath "$.expirationDays" == 90
jsonpath "$.expirationEnabled" == true
