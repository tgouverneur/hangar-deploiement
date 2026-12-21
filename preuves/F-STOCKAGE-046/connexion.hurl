# F-STOCKAGE-046 : configuration de la connexion à la base (RG-STOCKAGE-100, RG-STOCKAGE-102 ; X-004 : PostgreSQL seul) :
# les deux instances servent la connexion donnée par la configuration du déploiement (adresse jdbc:postgresql vers le service
# postgres de la pile, utilisateur, nombre de connexions, réglages en plus), sans mot de passe. Sans droit (essai
# obligatoire) : un utilisateur qui lit les stockages sans être administrateur reçoit 403.
POST {{base}}/api/v1/session
{"username": "{{utilisateur}}", "password": "{{mot_de_passe}}"}
HTTP 200
[Captures]
xsrf: cookie "XSRF-TOKEN"
[Asserts]
jsonpath "$.authenticated" == true

GET {{base}}/api/v1/database
HTTP 200
[Captures]
adresse: jsonpath "$.connectionAddress"
[Asserts]
jsonpath "$.connectionAddress" startsWith "jdbc:postgresql://postgres:5432/"
jsonpath "$.user" isString
jsonpath "$.maximumConnections" >= 1
jsonpath "$.extraSettings" isString
body not contains "password"

GET {{base}}/api/v1/database
HTTP 200
[Asserts]
jsonpath "$.connectionAddress" == "{{adresse}}"

POST {{base}}/api/v1/security/roles
X-XSRF-TOKEN: {{xsrf}}
{"id": "preuve-lecture-st-{{newUuid}}", "name": "Preuve lecture stockages {{newUuid}}", "description": "Preuve", "source": "local", "privileges": ["hangar-blobstores-read", "hangar-datastores-all"], "roles": []}
HTTP 201
[Captures]
r: jsonpath "$.id"

POST {{base}}/api/v1/security/local-users
X-XSRF-TOKEN: {{xsrf}}
{"userId": "preuve-{{newUuid}}", "firstName": "Preuve", "lastName": "Lecture", "email": "preuve-lecture@example.org", "status": "active", "password": "preuve-preuve-lecture", "roles": ["{{r}}"]}
HTTP 201
[Captures]
u: jsonpath "$.userId"

GET {{base}}/api/v1/database
[BasicAuth]
{{u}}: preuve-preuve-lecture
HTTP 403
[Asserts]
jsonpath "$.code" == "auth.forbidden"
body not contains "jdbc:"

DELETE {{base}}/api/v1/security/users/local/{{u}}
X-XSRF-TOKEN: {{xsrf}}
HTTP 204
[Asserts]
bytes count == 0
