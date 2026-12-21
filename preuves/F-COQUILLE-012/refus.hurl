# F-COQUILLE-012 : capacité « Interface settings » modifiée par l'API d'ADMIN (RG-COQUILLE-028 ; C18) : délai des requêtes 29
# (minimum 30) refusé sur properties.requestTimeLimit, titre vide refusé ; rien n'est changé (/ui/state garde les valeurs).
POST {{base}}/api/v1/session
{"username": "{{utilisateur}}", "password": "{{mot_de_passe}}"}
HTTP 200
[Captures]
xsrf: cookie "XSRF-TOKEN"

GET {{base}}/api/v1/capabilities
HTTP 200
[Captures]
id: jsonpath "$.items[?(@.typeId == 'ui-settings')].id" nth 0

PUT {{base}}/api/v1/capabilities/{{id}}
X-XSRF-TOKEN: {{xsrf}}
{"enabled": true, "notes": null, "properties": {"title": "Hangar", "debugAllowed": "true", "refreshIntervalSignedIn": "5", "refreshIntervalAnonymous": "60", "inactivityTimeout": "30", "requestTimeLimit": "29"}}
HTTP 400
[Asserts]
jsonpath "$.errors[*].field" includes "properties.requestTimeLimit"

PUT {{base}}/api/v1/capabilities/{{id}}
X-XSRF-TOKEN: {{xsrf}}
{"enabled": true, "notes": null, "properties": {"title": "", "debugAllowed": "true", "refreshIntervalSignedIn": "5", "refreshIntervalAnonymous": "60", "inactivityTimeout": "30", "requestTimeLimit": "60"}}
HTTP 400
[Asserts]
jsonpath "$.errors[*].field" includes "properties.title"

GET {{base}}/api/v1/ui/state
HTTP 200
[Asserts]
jsonpath "$.values.uiSettings.title" == "Hangar"
jsonpath "$.values.uiSettings.requestTimeLimit" == 60
