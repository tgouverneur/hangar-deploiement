#!/usr/bin/env bash
# X-002 (D-009, D-017), preuve rejouée à chaque vague contre la pile de ce dépôt (.env) :
# 1. grappe.py, sur le réseau interne de la pile, appelle backend-1 et backend-2 directement : session reconnue par
#    l'autre instance ; droits, accès invité et privilèges vus par l'autre en 5 s ; compte désactivé : session refusée
#    par l'autre (Q-SECURITE-007) ; déconnexion et secret de session réinitialisés valent pour les deux.
# 2. vague2.py (TRAITEMENTS, ADMIN, STOCKAGE), sur le réseau interne : capacité, niveau de journalisation, courriel, stockage
#    vus par l'autre instance en 5 s ; gel posé sur l'une, refusé par l'autre ; tâche créée sur l'une, lancée par l'autre ;
#    tâche chaque minute exécutée une seule fois par minute pour la grappe (3 min).
# 2 bis. vague3.py (DEPOTS, FORMATS, CONTENU), sur le réseau interne : dépôt créé sur l'une servi par l'autre en 5 s ;
#    fichier déposé sur l'une lu, parcouru et trouvé sur l'autre ; envoi par l'API sur l'une servi par l'autre ; écriture
#    unique départagée entre les deux (un 201, un 400) ; état d'un distant bloqué partagé ; suppression vue par l'autre.
# 2 ter. contenu-ra.py (rattrapage A, CONTENU) : étiquette créée, posée, supprimée sur l'une, vue par l'autre en 2 s ; même nom
#    créé en même temps sur les deux (un 201, un 409) ; paquet npm publié sur l'une, dans le contenu de l'autre (D-023).
# 2 quater. formats-ra.py (rattrapage A, FORMATS) : envoi docker par morceaux réparti sur les deux instances ; deux paquets
#    apt envoyés en même temps, un par instance, listés tous les deux, même Release servi ; même version npm publiée en même
#    temps sur les deux (un 200, un 403).
# 2 quinquies. securite-rb.py (rattrapage B, SECURITE) : certificat de confiance ajouté sur l'une, lu et dit « déjà approuvé »
#    par l'autre, retiré par l'autre ; réglages des jetons vus par l'autre en 5 s ; jeton obtenu sur l'une accepté par l'autre,
#    réinitialisé sur l'une et refusé par l'autre en 5 s ; royaume user-token retiré puis remis, vu par l'autre en 5 s.
# 2 sexies. traitements-rc.py (rattrapage C, TRAITEMENTS) : tâche qui dure (déplacement de 1 000 fichiers) lancée ; arrêt
#    demandé à l'instance qui ne l'exécute pas : « stopped », lu des deux côtés ; relancée par l'autre, finie « succeeded ».
# 2 octies. coquille-re.py (rattrapage E, COQUILLE) : accès anonyme coupé sur l'une, l'autre refuse About au visiteur (401,
#    sans en-tête Server) en 5 s ; Server annoncé au connecté par les deux ; rétabli sur l'autre, vu par la première en 5 s
#    (Q-COQUILLE-008, C62) ; titre des réglages de l'interface vu par l'autre en 5 s (C21).
# 2 nonies. contenu-re.py (rattrapage E, CONTENU) : abonnement webhook de dépôt créé sur l'une, suivi par l'autre en 5 s ; six
#    envois répartis sur les deux instances, exactement un appel par changement (RG-CONTENU-118) ; abonnement retiré sur
#    l'autre, plus aucun appel ; étiquette sans critère refusée par les deux (C109, Q-CONTENU-009).
# 2 decies. depots-re.py (rattrapage E, DEPOTS) : webhook global « repository » créé sur l'une, suivi par l'autre en 5 s ;
#    dépôt créé, modifié, supprimé tour à tour sur les deux : un seul CREATED, UPDATED, DELETED (RG-DEPOTS-120), avec le
#    nœud qui a fait le changement ; webhook coupé sur l'autre, plus aucun appel.
# 2 undecies. admin-re.py (rattrapage E, ADMIN) : webhook global « audit » créé sur l'une, suivi par l'autre en 5 s ; niveau de
#    journal posé sur l'une, retiré sur l'autre : un seul appel chacun, avec le nœud qui l'a fait (RG-ADMIN-028) ; coupé, plus
#    aucun appel ; sans droit : 403 sur les deux instances (webhook, capacités, niveaux, audit, support ZIP, nœuds), sans
#    identifiants : 401.
# 2 quaterdecies. admin-rf.py (rattrapage F, ADMIN ; Q-ADMIN-006, Q-ADMIN-007, Q-STOCKAGE-009 ; cas L07, Z07, Z08, Z09) : grappe
#    gelée, chaque instance appelée directement : marqueur, informations système et archive pour l'autre instance, archive
#    pour toutes : 503 server.read-only ; pour elle-même : marqueur écrit, rapport rendu, archive prête vue des deux ;
#    téléchargement et ticket : 503 sur les deux, archive rendue après le dégel ; ni jvm.log ni journaux de réplication.
# 2 terdecies. securite-re.py (rattrapage E, SECURITE) : annuaire LDAP créé sur l'une, lu, renommé, mis en tête et supprimé
#    par l'autre ; ldapuser (OpenLDAP de la pile) authentifié par les deux ; rôle local de ldapdan vu par l'autre en 5 s ;
#    cache vidé sur l'une, l'autre authentifie toujours ; capacité « Default role » coupée sur l'une : l'autre retire le
#    royaume default-role et le privilège de ldapdan en 5 s, remise sur l'autre : rendu en 5 s.
# 2 septies. reprise.py (rattrapage C, TRAITEMENTS, D-017), depuis l'hôte, par le répartiteur : l'instance qui exécute la tâche
#    est tuée (docker kill) ; l'autre la marque « interrupted », la relance une fois, elle finit « succeeded » ; l'instance
#    tuée est relancée.
# 2 quindecies. securite-e7.py (étape 7, SECURITE, F-SECURITE-029), depuis l'hôte, relancé sur le réseau interne : certificat
#    LDAPS du serveur TLS d'essai approuvé sur l'une : les deux instances joignent ldaps://serveur-tls avec le magasin en 5 s ;
#    retiré sur l'autre : les deux refusent de nouveau en 5 s ; sans la case du magasin, toujours refusé.
# 2 duodecies. stockage-re.py (rattrapage E, STOCKAGE, D-028, cas S41, S56), depuis l'hôte : grappe gelée 60 s : seules les
#    tables de la liste fermée de RG-STOCKAGE-112 sont écrites (pg_stat_user_tables), signal de vie des deux instances,
#    verrous et mesures écrits ; création refusée par les deux ; backend-2 arrêté proprement, vu arrêté, relancé pendant le
#    gel, il rejoint la grappe ; gel levé, création réussie.
# 2 quattuordecies. traitements-gel.py (rattrapage F, TRAITEMENTS, Q-TRAITEMENTS-006, cas T62), depuis l'hôte : tâche qui dure
#    lancée, grappe gelée : sa fin (résultat, date) enregistrée et lue des deux instances pendant le gel, jamais
#    « interrupted » (même au-delà du délai de battement) ; au dégel, ni « interrupted » ni relancée ; relancée ensuite, finie.
# 3. arret.py, par le répartiteur : 8 lecteurs et 3 écrivains pendant `docker stop` (arrêt propre) de backend-1 :
#    aucune requête perdue, session gardée ; l'instance est relancée ensuite.
# Comptes : ceux de la démonstration ([demo]) ; mot de passe administrateur : HANGAR_ADMIN_PASSWORD (.env).
# Code 0 : tout passe.
. "$(dirname "$0")/../../../outils/lib.sh"
p="$(projet)"; ici="$(cd "$(dirname "$0")" && pwd)"
mdp="$(valeur_env HANGAR_ADMIN_PASSWORD)"
docker run --rm --network "${p}_interne" -v "$ici:/x:ro" "$IMG_PYTHON" python -I /x/grappe.py "$mdp" || echec "X-002 : grappe en défaut"
docker run --rm --network "${p}_interne" -v "$ici:/x:ro" "$IMG_PYTHON" python -u -I /x/vague2.py "$mdp" || echec "X-002 : vague 2 en défaut"
docker run --rm --network "${p}_interne" -v "$ici:/x:ro" "$IMG_PYTHON" python -u -I /x/vague3.py "$mdp" || echec "X-002 : vague 3 en défaut"
docker run --rm --network "${p}_interne" -v "$ici:/x:ro" "$IMG_PYTHON" python -u -I /x/contenu-ra.py "$mdp" || echec "X-002 : rattrapage A (CONTENU) en défaut"
docker run --rm --network "${p}_interne" -v "$ici:/x:ro" -v "$ici/../../F-FORMATS-044:/apt:ro" "$IMG_PYTHON" python -u -I /x/formats-ra.py "$mdp" /apt/apt.hurl \
  || echec "X-002 : rattrapage A (FORMATS) en défaut"
docker run --rm --network "${p}_interne" -v "$ici:/x:ro" "$IMG_PYTHON" python -u -I /x/securite-rb.py "$mdp" \
  || echec "X-002 : rattrapage B (SECURITE) en défaut"
docker run --rm --network "${p}_interne" -v "$ici:/x:ro" "$IMG_PYTHON" python -u -I /x/traitements-rc.py "$mdp" \
  || echec "X-002 : rattrapage C (TRAITEMENTS) en défaut"
docker run --rm --network "${p}_interne" -v "$ici:/x:ro" "$IMG_PYTHON" python -u -I /x/coquille-re.py "$mdp" \
  || echec "X-002 : rattrapage E (COQUILLE) en défaut"
docker run --rm --network "${p}_interne" -v "$ici:/x:ro" "$IMG_PYTHON" python -u -I /x/contenu-re.py "$mdp" \
  || echec "X-002 : rattrapage E (CONTENU) en défaut"
docker run --rm --network "${p}_interne" -v "$ici:/x:ro" "$IMG_PYTHON" python -u -I /x/depots-re.py "$mdp" \
  || echec "X-002 : rattrapage E (DEPOTS) en défaut"
docker run --rm --network "${p}_interne" -v "$ici:/x:ro" "$IMG_PYTHON" python -u -I /x/admin-re.py "$mdp" \
  || echec "X-002 : rattrapage E (ADMIN) en défaut"
docker run --rm --network "${p}_interne" -v "$ici:/x:ro" "$IMG_PYTHON" python -u -I /x/admin-rf.py "$mdp" \
  || echec "X-002 : rattrapage F (ADMIN, gel) en défaut"
docker run --rm --network "${p}_interne" -v "$ici:/x:ro" "$IMG_PYTHON" python -u -I /x/securite-re.py "$mdp" \
  "$(valeur_env HANGAR_DEMO_LDAP_MOT_DE_PASSE)" || echec "X-002 : rattrapage E (SECURITE) en défaut"
python3 -I "$ici/securite-e7.py" "http://127.0.0.1:$(valeur_env HANGAR_PORT_HTTP 8080)" "$mdp" "$p" || echec "X-002 : contexte TLS de chaque instance (SECURITE, étape 7) en défaut"
python3 -I "$ici/stockage-re.py" "http://127.0.0.1:$(valeur_env HANGAR_PORT_HTTP 8080)" "$mdp" "$p" || echec "X-002 : gel de la grappe (STOCKAGE) en défaut"
for b in backend-1 backend-2; do
  attendre 120 docker exec "${p}-repartiteur-1" curl -sf "http://$b:8080$(valeur_env HANGAR_BACKEND_SANTE /actuator/health)" || echec "$b ne revient pas"
done
python3 -I "$ici/traitements-gel.py" "http://127.0.0.1:$(valeur_env HANGAR_PORT_HTTP 8080)" "$mdp" "$p" || echec "X-002 : état des tâches pendant le gel (TRAITEMENTS) en défaut"
python3 -I "$ici/reprise.py" "http://127.0.0.1:$(valeur_env HANGAR_PORT_HTTP 8080)" "$mdp" "$p" || echec "X-002 : reprise après arrêt brutal en défaut"
for b in backend-1 backend-2; do
  attendre 120 docker exec "${p}-repartiteur-1" curl -sf "http://$b:8080$(valeur_env HANGAR_BACKEND_SANTE /actuator/health)" || echec "$b ne revient pas"
done
python3 -I "$ici/arret.py" "http://127.0.0.1:$(valeur_env HANGAR_PORT_HTTP 8080)" "$mdp" "${p}-backend-1-1" || echec "X-002 : arrêt propre en défaut"
attendre 120 docker exec "${p}-repartiteur-1" curl -sf "http://backend-1:8080$(valeur_env HANGAR_BACKEND_SANTE /actuator/health)" || echec "backend-1 ne revient pas"
ok "X-002 : grappe et arrêt propre"
