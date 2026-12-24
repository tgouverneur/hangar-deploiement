# F-SOCLE-068 : page d'erreur HTML du serveur lui-même (RG-SOCLE-086, -087, -083, -089), hors API et hors dépôts. Le
# répartiteur envoie toute adresse de ses ports docker au serveur (repartiteur/nginx.conf) : une adresse qui n'est pas
# /v2 y atteint le serveur directement, sans passer par les écrans. Page « 404 · Hangar », jamais en cache, sans trace
# même avec ?debug.
GET http://127.0.0.1:{{docker_debut}}/aucune-page-ici?debug=true
Accept: text/html
HTTP 404
[Asserts]
header "Content-Type" contains "text/html"
header "Cache-Control" contains "no-store"
header "Pragma" == "no-cache"
header "Expires" == "0"
xpath "string(//title)" == "404 · Hangar"
xpath "string(//h1)" == "Not Found"
body contains "Nothing was found at this address"
body not contains "Exception"
body not contains "net.espix"
body not contains "be.civadis"
body not contains "Sonatype"
