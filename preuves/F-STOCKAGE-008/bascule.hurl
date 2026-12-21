# F-STOCKAGE-008 : stockage S3, compartiments de bascule (RG-STOCKAGE-046, cas S45) sur le MinIO de la pile : un stockage en
# région us-east-1 avec un compartiment de bascule en us-east-2 démarre ; il est relu avec sa réplique, région active
# « us-east-1 », rôle « main », sur les deux instances. Refus : réplique dans la région principale (« A replica cannot use the
# main region. »), réplique sans région explicite (DEFAULT), six répliques (« 5 replica buckets at most. Remove one to add
# another. ») ; rien n'est enregistré.
POST {{base}}/api/v1/session
{"username": "{{utilisateur}}", "password": "{{mot_de_passe}}"}
HTTP 200
[Captures]
xsrf: cookie "XSRF-TOKEN"
[Asserts]
jsonpath "$.authenticated" == true

POST {{base}}/api/v1/storages
X-XSRF-TOKEN: {{xsrf}}
{ "kind": "s3", "name": "p08-{{newUuid}}", "usageAlert": null,
  "s3": { "region": "us-east-1", "bucket": "preuve-s3", "prefix": "p08-{{newUuid}}",
          "credentials": { "accessKeyId": "{{s3_cle}}", "secretAccessKey": "{{s3_secret}}" },
          "connection": { "address": "http://minio:9000", "pathStyle": true },
          "replicas": [ { "region": "us-east-2", "bucket": "preuve-s3-bascule" } ] } }
HTTP 201
[Captures]
nom: jsonpath "$.name"
[Asserts]
jsonpath "$.status" == "running"
jsonpath "$.s3.replicas" count == 1
jsonpath "$.s3.replicas[0].region" == "us-east-2"
jsonpath "$.s3.replicas[0].bucket" == "preuve-s3-bascule"
jsonpath "$.activeRegion.region" == "us-east-1"
jsonpath "$.activeRegion.role" == "main"

GET {{base}}/api/v1/storages/{{nom}}
[Options]
retry: 10
retry-interval: 500
HTTP 200
[Asserts]
jsonpath "$.status" == "running"
jsonpath "$.s3.replicas[0].region" == "us-east-2"
jsonpath "$.activeRegion.role" == "main"

GET {{base}}/api/v1/storages/{{nom}}
[Options]
retry: 10
retry-interval: 500
HTTP 200
[Asserts]
jsonpath "$.status" == "running"
jsonpath "$.s3.replicas[0].bucket" == "preuve-s3-bascule"
jsonpath "$.activeRegion.region" == "us-east-1"

POST {{base}}/api/v1/storages
X-XSRF-TOKEN: {{xsrf}}
{ "kind": "s3", "name": "p08-refus", "usageAlert": null,
  "s3": { "region": "us-east-1", "bucket": "preuve-s3", "prefix": "p08-refus-a/",
          "credentials": { "accessKeyId": "{{s3_cle}}", "secretAccessKey": "{{s3_secret}}" },
          "connection": { "address": "http://minio:9000", "pathStyle": true },
          "replicas": [ { "region": "us-east-1", "bucket": "x" }, { "region": "DEFAULT", "bucket": "y" } ] } }
HTTP 400
[Asserts]
jsonpath "$.errors[?(@.field == 's3.replicas[0].region')].code" nth 0 == "stockage.s3.replica.main-region"
jsonpath "$.errors[?(@.field == 's3.replicas[0].region')].message" nth 0 == "A replica cannot use the main region."
jsonpath "$.errors[?(@.field == 's3.replicas[1].region')].code" nth 0 == "stockage.s3.replica.default-region"

POST {{base}}/api/v1/storages
X-XSRF-TOKEN: {{xsrf}}
{ "kind": "s3", "name": "p08-refus", "usageAlert": null,
  "s3": { "region": "us-east-1", "bucket": "preuve-s3", "prefix": "p08-refus-b/",
          "credentials": { "accessKeyId": "{{s3_cle}}", "secretAccessKey": "{{s3_secret}}" },
          "connection": { "address": "http://minio:9000", "pathStyle": true },
          "replicas": [ { "region": "eu-west-1", "bucket": "x" }, { "region": "eu-west-2", "bucket": "x" },
                        { "region": "eu-west-3", "bucket": "x" }, { "region": "eu-north-1", "bucket": "x" },
                        { "region": "eu-south-1", "bucket": "x" }, { "region": "eu-central-1", "bucket": "x" } ] } }
HTTP 400
[Asserts]
jsonpath "$.errors[?(@.field == 's3.replicas')].code" nth 0 == "stockage.s3.replicas.max"
jsonpath "$.errors[?(@.field == 's3.replicas')].message" nth 0 == "5 replica buckets at most. Remove one to add another."

GET {{base}}/api/v1/storages/p08-refus
HTTP 404
[Asserts]
bytes count >= 0

DELETE {{base}}/api/v1/storages/{{nom}}
X-XSRF-TOKEN: {{xsrf}}
HTTP 204
[Asserts]
bytes count == 0
