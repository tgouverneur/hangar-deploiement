# F-SECURITE-066 : page de connexion : ce qu'elle affiche vient des options de connexion (compte local, invité, SSO).
GET {{base}}/api/v1/security/sign-in-options
HTTP 200
[Asserts]
jsonpath "$.localSignIn" == true
jsonpath "$.singleSignOn" == null
jsonpath "$.guestAccess" isBoolean
