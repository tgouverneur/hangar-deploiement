# F-COQUILLE-003 : About Hangar, sans connexion : version, révision, date de construction, composants tiers.
GET {{base}}/api/v1/ui/about
HTTP 200
[Asserts]
jsonpath "$.version" isString
jsonpath "$.revision" isString
jsonpath "$.revision" != "unknown"
jsonpath "$.builtOn" isIsoDate
jsonpath "$.thirdParty" count > 10
