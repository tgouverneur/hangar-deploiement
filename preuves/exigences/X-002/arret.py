"""X-002, arrêt propre : lectures et écritures continues par le répartiteur pendant `docker stop` d'une instance.
python3 arret.py <base> <mot de passe admin> <conteneur à arrêter>. Code 0 : aucune requête perdue, session gardée."""
import json, subprocess, sys, threading, time, urllib.request, urllib.error

BASE, P, CONT = sys.argv[1] + '/api/v1', sys.argv[2], sys.argv[3]
cookies = {}


def req(m, path, body=None):
    h = {'Cookie': '; '.join(f'{k}={v}' for k, v in cookies.items())}
    if 'XSRF-TOKEN' in cookies:
        h['X-XSRF-TOKEN'] = cookies['XSRF-TOKEN']
    data = None
    if body is not None:
        data = json.dumps(body).encode(); h['Content-Type'] = 'application/json'
    r = urllib.request.Request(BASE + path, data=data, method=m, headers=h)
    try:
        resp = urllib.request.urlopen(r, timeout=30); code = resp.status
    except urllib.error.HTTPError as e:
        resp, code = e, e.code
    except Exception as e:  # connexion coupée
        return 0, str(e)
    for c in resp.headers.get_all('Set-Cookie') or []:
        k, v = c.split(';')[0].split('=', 1)
        cookies[k] = v
    return code, resp.read().decode()


req('GET', '/session')
assert req('POST', '/session', {'username': 'admin', 'password': P})[0] == 200
stop = False; res = {'lecture': [], 'ecriture': []}; lock = threading.Lock()


def lecteur():
    while not stop:
        c, t = req('GET', '/security/users?source=local')
        with lock: res['lecture'].append(c)


def ecrivain(n):
    i = 0
    while not stop:
        i += 1; nom = f'arret-{n}-{i}'
        c, t = req('POST', '/security/privileges', {'name': nom, 'description': 'arret', 'type': 'wildcard',
                                                    'properties': {'pattern': 'arret:read'}})
        with lock: res['ecriture'].append((c, nom))
        if c == 201:
            req('DELETE', f'/security/privileges/{nom}')


ths = [threading.Thread(target=lecteur) for _ in range(8)] + [threading.Thread(target=ecrivain, args=(n,)) for n in range(3)]
for t in ths: t.start()
time.sleep(3)
t0 = time.time(); subprocess.run(['docker', 'stop', CONT], check=True, capture_output=True)
print(f'{CONT} arrêté proprement en {time.time() - t0:.1f} s')
time.sleep(3)
stop = True
for t in ths: t.join()
lec = res['lecture']; ecr = [c for c, _ in res['ecriture']]
print(f"lectures : {len(lec)}, en défaut : {[c for c in lec if c != 200]}")
print(f"écritures : {len(ecr)}, en défaut : {[c for c in ecr if c != 201]}")
c, t = req('GET', '/session')
print('session après l\'arrêt :', c, json.loads(t).get('authenticated'))
subprocess.run(['docker', 'start', CONT], check=True, capture_output=True)
bad = [c for c in lec if c != 200] + [c for c in ecr if c != 201]
sys.exit(1 if bad or not json.loads(t).get('authenticated') else 0)
