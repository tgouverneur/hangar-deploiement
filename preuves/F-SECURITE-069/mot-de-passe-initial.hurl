# F-SECURITE-069 : fichier du mot de passe initial : chemin affiché seulement tant que l'administrateur n'a pas changé son
# mot de passe généré ; ici le mot de passe est donné par la configuration (HANGAR_ADMIN_PASSWORD) : rien n'est affiché.
GET {{base}}/api/v1/security/sign-in-options
HTTP 200
[Asserts]
jsonpath "$.initialAdminPasswordPath" == null
