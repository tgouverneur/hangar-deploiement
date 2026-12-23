"""Rattrapage F, FORMATS (F-FORMATS-039, -050, -054 ; RG-FORMATS-082, -102, -109 ; F-STOCKAGE-070, Q-TRAITEMENTS-004) :
restauration propre au format quand le plan de réparation recrée la fiche d'un fichier stocké sans fiche.
python3 formats-rf.py <base> <mot de passe admin> <préfixe des conteneurs (projet)>. Code 0 si tout passe.

Joué depuis l'hôte, par le répartiteur, comme les scénarios D-028 (aucune instance n'est tuée : le scénario a besoin de
PostgreSQL, ce que ni Hurl ni Playwright ne savent faire ; choix de la vérification FORMATS, rattrapage F). Pour chacun des
formats maven2, apt et raw : un dépôt hosted reçoit un fichier par le client du format (PUT maven, POST d'un paquet .deb,
PUT raw) ; les fiches (fichiers, composants, nœuds, recherche) du dépôt sont effacées en base, le fichier stocké reste
(aucune ligne « orpheline ») : c'est un fichier stocké sans fiche. « Prepare repair plan », bornée au dépôt et aux
30 dernières minutes, prépare un plan ; « Apply repair plans » recrée la fiche avec le composant que donne la restauration
du format : maven2 groupId / artifactId / version et genre ARTIFACT ; apt architecture / paquet / version, genre DEB ;
raw dossier / chemin. Le fichier est de nouveau servi par /repository/ avec son contenu. Les tâches de la démonstration
sont remises comme avant ; les dépôts sont supprimés.
"""
import base64, json, os, re, subprocess, sys, time, urllib.request, urllib.error, uuid

BASE, P, PROJET = sys.argv[1], sys.argv[2], sys.argv[3]


def compte_admin(mdp):
    """Administrateur de la pile (X-014, RG-SECURITE-151 : plus de compte « admin » sur une pile neuve) : celui que le
    setup de la démonstration crée (.env : HANGAR_DEMO_UTILISATEUR, HANGAR_DEMO_MOT_DE_PASSE) ; à défaut, « admin »."""
    import os, pathlib
    def lire(cle):
        if os.environ.get(cle):
            return os.environ[cle]
        for f in ('.env', '.env.example'):
            p = pathlib.Path(__file__).resolve().parents[3] / f
            if p.is_file():
                for ligne in p.read_text(encoding='utf-8').splitlines():
                    if ligne.startswith(cle + '='):
                        return ligne.split('=', 1)[1].strip()
        return None
    nom, secret = lire('HANGAR_DEMO_UTILISATEUR'), lire('HANGAR_DEMO_MOT_DE_PASSE')
    return (nom, secret) if nom and secret else ('admin', mdp)


COMPTE, P = compte_admin(P)
ICI = os.path.dirname(os.path.abspath(__file__))
BASIC = 'Basic ' + base64.b64encode(f'{COMPTE}:{P}'.encode()).decode()
ok = ko = 0


def env(cle, defaut):
    chemin = os.path.join(ICI, '..', '..', '..', '.env')
    try:
        for ligne in open(chemin, encoding='utf-8'):
            if ligne.startswith(cle + '='):
                return ligne.split('=', 1)[1].strip() or defaut
    except OSError:
        pass
    return defaut


BASE_SQL = ['docker', 'exec', f'{PROJET}-postgres-1', 'psql', '-U', env('HANGAR_DB_USER', 'hangar'), '-d',
            env('HANGAR_DB_NAME', 'hangar'), '-tAF', '|', '-v', 'ON_ERROR_STOP=1', '-c']


def sql(q):
    return subprocess.run(BASE_SQL + [q], capture_output=True, text=True, check=True).stdout.strip()


def http(url, m='GET', data=None, headers=None):
    h = {'Authorization': BASIC}
    h.update(headers or {})
    r = urllib.request.Request(url, data=data, method=m, headers=h)
    try:
        resp = urllib.request.urlopen(r, timeout=60); code = resp.status
    except urllib.error.HTTPError as e:
        resp = e; code = e.code
    return code, resp.read()


def api(m, path, body=None):
    code, txt = http(BASE + '/api/v1' + path, m, None if body is None else json.dumps(body).encode(),
                     {'Content-Type': 'application/json', 'Accept': 'application/json'})
    try:
        return code, json.loads(txt or b'{}')
    except ValueError:
        return code, {}


def verif(lib, obtenu, attendu):
    global ok, ko
    if obtenu == attendu:
        ok += 1; print(f'OK    {lib} ({obtenu})', flush=True)
    else:
        ko += 1; print(f'ECHEC {lib} : obtenu {obtenu!r}, attendu {attendu!r}', flush=True)


def attendre(f, limite=60.0):
    t0 = time.time()
    while True:
        r = f()
        if r or time.time() - t0 >= limite:
            return r
        time.sleep(1)


def lit(s):
    return "'" + s.replace("'", "''") + "'"


def tache(kind):
    code, r = api('GET', f'/tasks?kind={kind}')
    return r.get('items', []) if code == 200 else []


def lancer(tid):
    avant = api('GET', f'/tasks/{tid}')[1].get('lastRun')
    code, _ = api('POST', f'/tasks/{tid}/run')
    verif(f'tâche {tid} lancée', code, 200)

    def fini():
        r = api('GET', f'/tasks/{tid}')[1]
        lr = r.get('lastRun')
        return r if lr and lr != avant and r.get('state') == 'scheduled' else None
    return attendre(fini, 90) or {}


commun = {'online': True, 'storage': {'name': 'default', 'checkContentType': False}, 'hosted': {'uploadPolicy': 'ALLOW'}}
cle_apt = json.loads(re.search(r'^(\{"name": "preuve-.*"aptSigning".*\})$',
                               open(os.path.join(ICI, '..', '..', 'F-FORMATS-044', 'apt.hurl')).read(), re.M).group(1))['aptSigning']
suffixe = uuid.uuid4().hex[:8]
depots = {
    'maven2': {'name': f'rf-maven-{suffixe}', 'format': 'maven2', 'kind': 'hosted', **commun,
               'maven': {'versionPolicy': 'RELEASE', 'layoutPolicy': 'STRICT', 'contentDisposition': 'INLINE'}},
    'apt': {'name': f'rf-apt-{suffixe}', 'format': 'apt', 'kind': 'hosted', **commun, 'apt': {'distribution': 'stable'},
            'aptSigning': {'privateKey': cle_apt['privateKey'], 'passphrase': cle_apt.get('passphrase')}},
    'raw': {'name': f'rf-raw-{suffixe}', 'format': 'raw', 'kind': 'hosted', **commun, 'raw': {'contentDisposition': 'INLINE'}},
}
jar = b'PK\x03\x04 preuve F-FORMATS-039 ' + os.urandom(64)
deb = open(os.path.join(ICI, 'preuve-outil_1.0_amd64.deb'), 'rb').read()
texte = b'preuve F-FORMATS-054 ' + suffixe.encode()
envois = {
    'maven2': ('PUT', '/com/example/rf/demo-rf/1.0/demo-rf-1.0.jar', jar, {}),
    'apt': ('POST', '/', deb, {'Content-Type': 'application/vnd.debian.binary-package'}),
    'raw': ('PUT', '/docs/rf/note.txt', texte, {}),
}
# Fichier attendu après la recréation : chemin, octets, genre, (espace de noms, nom, version) du composant.
attendus = {
    'maven2': ('/com/example/rf/demo-rf/1.0/demo-rf-1.0.jar', jar, 'ARTIFACT', ('com.example.rf', 'demo-rf', '1.0')),
    'apt': (None, deb, 'DEB', ('amd64', 'preuve-outil', '1.0')),
    'raw': ('/docs/rf/note.txt', texte, None, ('/docs/rf', 'docs/rf/note.txt', '')),
}

# Tâches uniques de la démonstration : gardées pour être remises à la fin.
demo = {k: tache(k) for k in ('repair-plan.prepare', 'repair-plan.apply')}
demo_def = {}
for k, items in demo.items():
    if items:
        c, d = api('GET', f"/tasks/{items[0]['id']}")
        demo_def[k] = d if c == 200 else None
try:
    for k, items in demo.items():
        for t in items:
            verif(f'tâche de démonstration {k} retirée le temps du scénario', api('DELETE', f"/tasks/{t['id']}")[0], 204)
    code, appl = api('POST', '/tasks', {'kind': 'repair-plan.apply', 'name': 'Apply repair plans (rf)', 'enabled': True,
                                        'notifyOn': 'failure', 'properties': {}, 'frequency': {'kind': 'on-demand'}})
    verif('tâche « Apply repair plans » créée', code, 201)
    for fmt, corps in depots.items():
        nom = corps['name']
        code, _ = api('POST', '/repositories', corps)
        verif(f'{fmt} : dépôt {nom} créé', code, 201)
        m, chemin, octets, h = envois[fmt]
        code = attendre(lambda: (lambda c: c if c in (200, 201, 204) else None)(
            http(f'{BASE}/repository/{nom}{chemin}', m, octets, h)[0]), 20)
        verif(f'{fmt} : fichier envoyé par le client du format', code in (200, 201, 204), True)
        q = f"select id, chemin, blob_id, composant_id from contenu_fichier where depot = {lit(nom)}"
        q += " and chemin like '/pool/%.deb'" if fmt == 'apt' else f" and chemin = {lit(attendus[fmt][0])}"
        ligne = attendre(lambda: sql(q), 20)
        verif(f'{fmt} : une fiche avec composant avant l\'effacement', len(ligne.splitlines()) == 1 and ligne.split('|')[3] != '', True)
        fid, chemin_fiche, blob, comp_id = ligne.splitlines()[0].split('|')
        comp_avant = tuple(sql(f"select espace_noms, nom, version from contenu_composant where id = {comp_id}").split('|'))
        verif(f'{fmt} : composant donné à l\'envoi', comp_avant, attendus[fmt][3])
        # Effacement des fiches du dépôt en base, le fichier stocké reste : fichier stocké sans fiche.
        sql(f"""begin;
            delete from contenu_noeud where depot = {lit(nom)};
            delete from contenu_recherche where depot = {lit(nom)};
            delete from contenu_fichier where depot = {lit(nom)};
            delete from contenu_composant where depot = {lit(nom)};
            delete from contenu_blob_orphelin where blob_id = {lit(blob)};
            commit;""")
        verif(f'{fmt} : plus aucune fiche ni composant', sql(
            f"select (select count(*) from contenu_fichier where depot = {lit(nom)}) + "
            f"(select count(*) from contenu_composant where depot = {lit(nom)})"), '0')
        verif(f'{fmt} : /repository/ ne sert plus le fichier', http(f'{BASE}/repository/{nom}{chemin_fiche}')[0], 404)
        code, prep = api('POST', '/tasks', {
            'kind': 'repair-plan.prepare', 'name': f'Prepare repair plan (rf {fmt})', 'enabled': True, 'notifyOn': 'failure',
            'properties': {'period': 'recent', 'periodDays': '0', 'periodHours': '0', 'periodMinutes': '30',
                           'repositoryName': nom}, 'frequency': {'kind': 'on-demand'}})
        verif(f'{fmt} : tâche « Prepare repair plan » créée', code, 201)
        r = lancer(prep['id'])
        verif(f'{fmt} : plan préparé', ((r.get('lastRun') or {}).get('outcome'), (r.get('lastRun') or {}).get('planReady')),
              ('succeeded', True))
        verif(f'{fmt} : écart « file-without-record » du fichier au plan', sql(
            f"select count(*) from stockage_plan_ecart where genre = 'file-without-record' and blob_id = {lit(blob)}"), '1')
        r = lancer(appl['id'])
        verif(f'{fmt} : plan appliqué', (r.get('lastRun') or {}).get('outcome'), 'succeeded')
        api('DELETE', f"/tasks/{prep['id']}")
        chemin_att, octets_att, genre_att, comp_att = attendus[fmt]
        ligne = sql(f"""select f.chemin, coalesce(f.genre, ''), f.blob_id, f.envoye_par, c.espace_noms, c.nom, c.version
                        from contenu_fichier f left join contenu_composant c on c.id = f.composant_id
                        where f.depot = {lit(nom)} and f.blob_id = {lit(blob)}""")
        verif(f'{fmt} : fiche recréée sur le même fichier stocké', len(ligne.splitlines()), 1)
        if ligne:
            ch, genre, _, par, esp, cnom, ver = ligne.split('|')
            verif(f'{fmt} : chemin de la fiche recréée', ch, chemin_fiche)
            verif(f'{fmt} : genre de la fiche recréée', genre, genre_att or '')
            verif(f'{fmt} : auteur de la recréation', par, '*SYSTEM')
            verif(f'{fmt} : composant recréé, le même qu\'à l\'envoi (espace, nom, version)', (esp, cnom, ver), comp_att)
        code, corps = http(f'{BASE}/repository/{nom}{chemin_fiche}')
        verif(f'{fmt} : fichier de nouveau servi par /repository/, même contenu', (code, corps == octets_att), (200, True))
        code, arbre = api('GET', f'/browse/repositories/{nom}/tree?path=%2F')
        verif(f'{fmt} : dossier de nouveau dans l\'arbre', code == 200 and len(arbre.get('items', [])) >= 1, True)
    api('DELETE', f"/tasks/{appl['id']}")
finally:
    for k, d in demo_def.items():
        if d:
            corps = {x: d.get(x) for x in ('kind', 'name', 'enabled', 'notifyOn', 'properties', 'frequency')}
            for t in tache(k):
                api('DELETE', f"/tasks/{t['id']}")
            verif(f'tâche de démonstration {k} remise', api('POST', '/tasks', corps)[0], 201)
    for corps in depots.values():
        api('DELETE', f"/repositories/{corps['name']}")

print(f'{ok} OK, {ko} en échec')
sys.exit(1 if ko else 0)
