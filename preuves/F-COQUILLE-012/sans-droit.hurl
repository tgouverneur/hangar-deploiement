# F-COQUILLE-012, F-COQUILLE-048 : sans droit sur les capacités (RG-COQUILLE-026, RG-COQUILLE-069) : alice ne lit ni ne change
# « Interface settings », ni ne crée « Page banners » (403) ; sans identifiants : 401 ; les réglages restent ceux d'avant.
POST {{base}}/api/v1/session
{"username": "{{utilisateur}}", "password": "{{mot_de_passe}}"}
HTTP 200
[Captures]
xsrf: cookie "XSRF-TOKEN"

GET {{base}}/api/v1/capabilities
HTTP 200
[Captures]
id: jsonpath "$.items[?(@.typeId == 'ui-settings')].id" nth 0

DELETE {{base}}/api/v1/session
X-XSRF-TOKEN: {{xsrf}}
HTTP 204
[Asserts]
bytes count == 0

GET {{base}}/api/v1/capabilities/{{id}}
HTTP 401
[Asserts]
jsonpath "$.code" == "auth.required"

GET {{base}}/api/v1/capabilities/{{id}}
[BasicAuth]
alice: demo-alice-2026
HTTP 403
[Asserts]
jsonpath "$.code" == "auth.forbidden"
jsonpath "$.properties" not exists

PUT {{base}}/api/v1/capabilities/{{id}}
[BasicAuth]
alice: demo-alice-2026
{"enabled": true, "notes": null, "properties": {"title": "Pris par alice", "debugAllowed": "true", "refreshIntervalSignedIn": "5", "refreshIntervalAnonymous": "60", "inactivityTimeout": "30", "requestTimeLimit": "60"}}
HTTP 403
[Asserts]
jsonpath "$.code" == "auth.forbidden"

POST {{base}}/api/v1/capabilities
[BasicAuth]
alice: demo-alice-2026
{"typeId": "page-banners", "notes": null, "properties": {"showTopBanner": "true", "topBannerHtml": "alice", "showBottomBanner": "false", "bottomBannerHtml": ""}}
HTTP 403
[Asserts]
jsonpath "$.code" == "auth.forbidden"

GET {{base}}/api/v1/capabilities/{{id}}
[BasicAuth]
{{utilisateur}}: {{mot_de_passe}}
HTTP 200
[Asserts]
jsonpath "$.properties.title" != "Pris par alice"

GET {{base}}/api/v1/ui/state
HTTP 200
[Asserts]
jsonpath "$.values.uiSettings.title" != "Pris par alice"
jsonpath "$.values.banners.topHtml" not contains "alice"
