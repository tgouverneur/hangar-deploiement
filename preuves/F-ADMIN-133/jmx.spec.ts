// F-ADMIN-133 : inspecteur d'événements de débogage (JMX) : objet hangar:type=DebugEventInspector de chaque instance, coupé
// par défaut (Enabled false ; paramètre hangar.event.debug-inspector.enabled absent de la pile), lu dans info/jmx.json.
import { api, expect, test } from '../aide-ecrans';
import { archive } from '../aide-admin';

test('JMX : inspecteur d’événements coupé par défaut', async () => {
  test.setTimeout(90_000);
  const ctx = await api();
  const vus = new Set<string>();
  for (let i = 0; i < 8 && vus.size < 2; i++) {
    const { entrees, instance } = await archive(ctx, { jmx: true });
    const jmx = JSON.parse(entrees.get('info/jmx.json')!.toString());
    expect(jmx[`hangar:instance=${instance},type=DebugEventInspector`]).toEqual({ Enabled: false });
    vus.add(instance);
  }
  expect(vus.size).toBe(2);
  await ctx.dispose();
});
