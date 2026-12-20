// F-ADMIN-087 : support ZIP, case « JMX information » seule (RG-ADMIN-069) : info/jmx.json, chaque objet de gestion avec ses
// attributs lisibles, dont ceux de Hangar (hangar:type=…,instance=<nœud>, E-ADMIN-005).
import { api, expect, test } from '../aide-ecrans';
import { archive } from '../aide-admin';

test('Support ZIP : informations JMX', async () => {
  test.setTimeout(120_000);
  const ctx = await api();
  const { entrees, instance } = await archive(ctx, { jmx: true });
  expect([...entrees.keys()]).toEqual(['info/jmx.json']);
  const jmx = JSON.parse(entrees.get('info/jmx.json')!.toString());
  expect(jmx['JMImplementation:type=MBeanServerDelegate']).toBeTruthy();
  expect(jmx[`hangar:instance=${instance},type=Lifecycle`]).toEqual({ Phase: 'TASKS' });
  expect(Object.keys(jmx).some((k) => k.startsWith('java.lang:type=Memory'))).toBe(true);
  await ctx.dispose();
});
