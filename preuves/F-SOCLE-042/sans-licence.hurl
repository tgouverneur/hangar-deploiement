# F-SOCLE-042 : Hangar n'a pas de licence de produit (RG-SOCLE-027, RG-SOCLE-028) : l'état des écrans ne porte ni
# licence ni condition « licenseValid » ; le code est sous Apache 2.0, dont le texte est publié avec les écrans (D-020).
GET {{base}}/api/v1/ui/state
HTTP 200
[Asserts]
jsonpath "$.values.license" not exists
jsonpath "$.values.licenseValid" not exists
body not contains "licenseValid"

GET {{base}}/LICENSE.txt
HTTP 200
[Asserts]
body contains "Apache License"
body contains "Version 2.0"
