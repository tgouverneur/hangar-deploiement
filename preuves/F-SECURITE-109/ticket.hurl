# F-SECURITE-109 : durée de validité des tickets de reconfirmation : le ticket porte son expiration ; 20 s par défaut : encore
# accepté après 15 s, refusé après 21 s (403). Le ticket sert à « mon jeton » (jetons actifs : état de la démonstration).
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

POST {{base}}/api/v1/ui/password-confirmations
X-XSRF-TOKEN: {{xsrf}}
{
  "username": "{{utilisateur}}",
  "password": "{{mot_de_passe}}"
}
HTTP 201
[Captures]
t1: jsonpath "$.ticket"
[Asserts]
jsonpath "$.ticket" isString
jsonpath "$.expiresAt" isIsoDate

POST {{base}}/api/v1/security/account/token/reveal
X-XSRF-TOKEN: {{xsrf}}
[Options]
delay: 21000
{ "ticket": "{{t1}}" }
HTTP 403
[Asserts]
jsonpath "$.status" == 403

POST {{base}}/api/v1/ui/password-confirmations
X-XSRF-TOKEN: {{xsrf}}
{
  "username": "{{utilisateur}}",
  "password": "{{mot_de_passe}}"
}
HTTP 201
[Captures]
t2: jsonpath "$.ticket"
[Asserts]
jsonpath "$.ticket" isString

POST {{base}}/api/v1/security/account/token/reveal
X-XSRF-TOKEN: {{xsrf}}
[Options]
delay: 15000
{ "ticket": "{{t2}}" }
HTTP *
[Asserts]
status >= 200
status <= 201
jsonpath "$.nameCode" isString
