# F-SECURITE-110 (X-014, RG-SECURITE-151) : au premier démarrage, Hangar ne crée que l'invité anonymous (rôle hangar-anonymous,
# non supprimable) ; le compte administrateur est celui que le setup a créé (ici le compte de la pile, rôle hangar-admin). Le
# premier démarrage d'une base vierge (seul anonymous, aucun admin) est vu par exigences/X-014/setup-securite.py (scenario).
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

GET {{base}}/api/v1/security/users/local/{{utilisateur}}
HTTP 200
[Asserts]
jsonpath "$.roles" contains "hangar-admin"

GET {{base}}/api/v1/security/users/local/anonymous
HTTP 200
[Asserts]
jsonpath "$.roles" contains "hangar-anonymous"
jsonpath "$.deletable" == false
