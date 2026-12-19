# F-COQUILLE-013 : utilisateur courant et ses droits (GET /api/v1/session, commun.yaml).
# Sans session : 200 « non connecté » (pas 401) ; connecté : identifiant et privilèges.
GET {{base}}/api/v1/session
HTTP 200
[Asserts]
jsonpath "$.authenticated" == false
jsonpath "$.userId" == null
jsonpath "$.privileges" count == 0

GET {{base}}/api/v1/session
[BasicAuth]
{{utilisateur}}: {{mot_de_passe}}
HTTP 200
[Asserts]
jsonpath "$.authenticated" == true
jsonpath "$.userId" == "{{utilisateur}}"
jsonpath "$.privileges" count > 0
