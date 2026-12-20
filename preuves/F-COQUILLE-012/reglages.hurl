# F-COQUILLE-012 : capacité « Interface settings » : valeurs par défaut transmises aux écrans (titre Hangar, 5 s, 60 s,
# 30 min, 60 s, débogage permis).
GET {{base}}/api/v1/ui/state
HTTP 200
[Asserts]
jsonpath "$.values.uiSettings.title" == "Hangar"
jsonpath "$.values.uiSettings.refreshIntervalSignedIn" == 5
jsonpath "$.values.uiSettings.refreshIntervalAnonymous" == 60
jsonpath "$.values.uiSettings.inactivityTimeout" == 30
jsonpath "$.values.uiSettings.requestTimeLimit" == 60
jsonpath "$.values.uiSettings.debugAllowed" == true
