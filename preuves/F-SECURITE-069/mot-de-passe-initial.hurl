# F-SECURITE-069 (X-014, RG-SECURITE-151) : plus de mot de passe administrateur initial ni de fichier admin.password ; la
# page de connexion n'annonce plus rien : les options de connexion n'ont plus de champ initialAdminPasswordPath. L'absence du
# fichier et du compte sur une installation neuve est vue par exigences/X-014/setup-securite.py (fichier scenario).
GET {{base}}/api/v1/security/sign-in-options
HTTP 200
[Asserts]
jsonpath "$.initialAdminPasswordPath" not exists
