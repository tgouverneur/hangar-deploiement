# F-COQUILLE-048 : capacité « Page banners » (RG-COQUILLE-070, RG-COQUILLE-071 ; C35). La démonstration ([demo]) l'active avec
# le bandeau du haut « <b>Test</b> <img src="$baseUrl/logo.svg"> » : l'état des écrans le transmet, $baseUrl remplacé par
# l'adresse de Hangar, bandeau du bas inactif. Sans la démonstration, la capacité est absente (aucun bandeau) :
# F-COQUILLE-021/ecran.spec.ts joue la création et le retrait.
GET {{base}}/api/v1/ui/state
HTTP 200
[Asserts]
jsonpath "$.values.banners.topEnabled" == true
jsonpath "$.values.banners.topHtml" contains "<b>Test</b>"
jsonpath "$.values.banners.topHtml" not contains "$baseUrl"
jsonpath "$.values.banners.topHtml" contains "/logo.svg"
jsonpath "$.values.banners.bottomEnabled" == false
