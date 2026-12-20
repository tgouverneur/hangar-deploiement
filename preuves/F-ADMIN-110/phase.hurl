# F-ADMIN-110 : phase du cycle de vie de l'instance qui répond (TASKS : démarrée), sans session.
GET {{base}}/api/v1/lifecycle/phase
HTTP 200
[Asserts]
jsonpath "$.phase" == "TASKS"
