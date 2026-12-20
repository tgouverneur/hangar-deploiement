// F-ADMIN-046 : répartition et format des journaux (RG-ADMIN-041, RG-SOCLE-065 à RG-SOCLE-074) : hangar.log au format
// « date heure,ms+zone NIVEAU [fil] <nœud> <utilisateur> <journaliseur> - message » avec le nom de l'instance ; cluster.log
// ne prend que les messages de grappe (hangar.cluster) ; request.log au format d'accès ; les requêtes sortantes (webhook)
// vont dans outbound-request.log et pas dans hangar.log.
import { api, expect, test } from '../aide-ecrans';
import { journaux } from '../aide-admin';

test('Journaux : répartition et format', async () => {
  const ctx = await api();
  const ligne = /^\d{4}-\d\d-\d\d \d\d:\d\d:\d\d,\d{3}[+-]\d{4} (TRACE|DEBUG|INFO|WARN|ERROR) +\[[^\]]+\] (\S+) \S+ (\S+) - /;
  for (const [instance, t] of await journaux(ctx, 'hangar.log')) {
    const l = t.split('\n').filter((x) => ligne.test(x));
    expect(l.length, instance).toBeGreaterThan(10);
    expect(l.every((x) => ligne.exec(x)![2] === instance)).toBe(true);
    expect(l.some((x) => ligne.exec(x)![3] === 'hangar.cluster')).toBe(false);
  }
  for (const [instance, t] of await journaux(ctx, 'cluster.log')) {
    const l = t.split('\n').filter((x) => ligne.test(x));
    expect(l.length, instance).toBeGreaterThan(0);
    expect(l.every((x) => ligne.exec(x)![3] === 'hangar.cluster' && ligne.exec(x)![2] === instance)).toBe(true);
  }
  const acces = /^\S+ - \S+ \[\d\d\/\w{3}\/\d{4}:\d\d:\d\d:\d\d [+-]\d{4}\] "[A-Z]+ \S+ HTTP\/1\.1" \d{3} /;
  for (const [instance, t] of await journaux(ctx, 'request.log')) {
    const l = t.split('\n').filter((x) => x.trim() !== '');
    expect(l.length, instance).toBeGreaterThan(0);
    expect(l.slice(-20).every((x) => acces.test(x)), instance).toBe(true);
  }
  await ctx.dispose();
});
