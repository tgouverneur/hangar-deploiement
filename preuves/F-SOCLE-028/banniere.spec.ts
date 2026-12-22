// F-SOCLE-028 (RG-SOCLE-030, RG-SOCLE-022) : une fois le serveur HTTP démarré, chaque instance écrit dans son journal principal
// « Hangar <version> (<8 premiers caractères de la révision>) is up » entre deux lignes de tirets, sans nom d'édition ni
// « Nexus » ; version et révision sont celles que donne l'écran About. Lu depuis le début de hangar.log de chaque instance
// (from=0). Limite : la rotation quotidienne de hangar.log ; une pile démarrée un autre jour n'a plus la bannière dans le
// fichier du jour (elle est dans l'archive .gz de son jour de démarrage). Vérification SOCLE (rattrapage F, 2026-12-22).
import { api, expect, test } from '../aide-ecrans';

test('Bannière de démarrage dans le journal principal de chaque instance', async () => {
  const ctx = await api();
  const about = await (await ctx.get('/api/v1/ui/about')).json();
  const instances = (await (await ctx.get('/api/v1/logs/instances')).json()).items as { id: string; name: string }[];
  expect(instances).toHaveLength(2);
  const tirets = '-------------------------------------------------';
  for (const i of instances) {
    const r = await ctx.get(`/api/v1/logs/instances/${i.id}/files/content?name=hangar.log&from=0`);
    expect(r.status(), `hangar.log de ${i.name}`).toBe(200);
    const texte = await r.text();
    // La dernière bannière : une pile mise à jour (volumes gardés) redémarrée le même jour a aussi celles des versions
    // précédentes plus haut dans le fichier (vu au rejeu complet du 2026-12-22).
    const toutes = [...texte.matchAll(/\n-{49}\n\nHangar (\S+) \(([0-9a-f]{8})\) is up\n\n-{49}\n/g)];
    const m = toutes.length ? toutes[toutes.length - 1] : null;
    expect(m, `bannière dans hangar.log de ${i.name}`).not.toBeNull();
    expect(m![1]).toBe(about.version);
    expect(String(about.revision ?? about.buildRevision ?? '')).toContain(m![2]);
    expect(texte).toContain(tirets);
    expect(texte).not.toMatch(/Nexus|Sonatype|CORE|edition/);
  }
  await ctx.dispose();
});
