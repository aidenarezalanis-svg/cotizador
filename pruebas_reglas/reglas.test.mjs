// Pruebas de seguridad de firestore.rules con el emulador de Firebase.
//
// Correr desde la raíz del proyecto:
//   cd pruebas_reglas && npm install && cd ..
//   firebase emulators:exec --only firestore --project demo-ifix "npm --prefix pruebas_reglas test"
//
// Cada prueba describe algo que un cliente NO debe poder hacer (o sí).

import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { after, before, beforeEach, describe, test } from 'node:test';
import {
  assertFails,
  assertSucceeds,
  initializeTestEnvironment,
} from '@firebase/rules-unit-testing';
import {
  collection,
  doc,
  getCountFromServer,
  getDoc,
  getDocs,
  query,
  serverTimestamp,
  setDoc,
  updateDoc,
  where,
} from 'firebase/firestore';

let env;

const CLIENTE = 'cliente1';
const OTRO_CLIENTE = 'cliente2';
const ROSI = 'rosi';

before(async () => {
  env = await initializeTestEnvironment({
    projectId: 'demo-ifix',
    firestore: {
      rules: readFileSync(new URL('../firestore.rules', import.meta.url), 'utf8'),
      host: '127.0.0.1',
      port: 8080,
    },
  });
});

after(async () => {
  await env?.cleanup();
});

beforeEach(async () => {
  await env.clearFirestore();
  // Rosi es admin porque tiene documento en /admins (se crea "desde la consola").
  await env.withSecurityRulesDisabled(async (ctx) => {
    await setDoc(doc(ctx.firestore(), 'admins', ROSI), { nombre: 'Rosi' });
  });
});

const db = (uid, email = `${uid}@hospital.mx`) =>
  env.authenticatedContext(uid, { email }).firestore();

/** Cotización válida de diagnóstico de tomografía en Cuernavaca. */
function diagnosticoValido(ownerId, extra = {}) {
  return {
    ownerId,
    folio: 'DXTCHT181226',
    serviceType: 'diagnostico',
    modalityId: 'tomografia',
    modalityLabel: 'Tomografía',
    equipmentName: 'Tomógrafo',
    brand: 'Siemens Healthineers',
    model: 'SOMATOM go.Top',
    problemDescription: 'Error E-402 al iniciar el estudio',
    photoUrls: ['data:image/jpeg;base64,AAAA'],
    hospitalName: 'Hospital test',
    city: 'Cuernavaca',
    notificationEmail: `${ownerId}@hospital.mx`,
    diagnosticConcept: 'Diagnóstico Tomografía (DX-TC-01)',
    diagnosticCode: 'DX-TC-01',
    diagnosticPrice: 8500,
    travelLabel: 'Viáticos Zona Centro',
    travelPrice: 2100,
    subtotal: 10600,
    iva: 1696,
    total: 12296,
    status: 'generada',
    createdAt: serverTimestamp(),
    updatedAt: serverTimestamp(),
    ...extra,
  };
}

/** Correctivo: llega en cero y en revisión. */
function correctivoValido(ownerId, extra = {}) {
  return diagnosticoValido(ownerId, {
    folio: 'MCMRHT181226',
    serviceType: 'correctivo',
    modalityId: 'resonancia',
    modalityLabel: 'Resonancia',
    diagnosticConcept: 'Mantenimiento correctivo Resonancia (MC-MR-01)',
    diagnosticCode: 'MC-MR-01',
    diagnosticPrice: 0,
    travelPrice: 0,
    subtotal: 0,
    iva: 0,
    total: 0,
    status: 'pendiente_asesor',
    ...extra,
  });
}

/** Guarda una cotización sin pasar por las reglas (estado inicial de la prueba). */
async function sembrar(id, data) {
  await env.withSecurityRulesDisabled(async (ctx) => {
    const { createdAt, updatedAt, ...resto } = data;
    await setDoc(doc(ctx.firestore(), 'quotes', id), {
      ...resto,
      createdAt: new Date(),
      updatedAt: new Date(),
    });
  });
}

// ---------------------------------------------------------------- Crear

describe('Crear cotizaciones', () => {
  test('un cliente crea un diagnóstico con precio de catálogo', async () => {
    await assertSucceeds(
      setDoc(doc(db(CLIENTE), 'quotes', 'q1'), diagnosticoValido(CLIENTE)),
    );
  });

  test('un cliente NO puede inventar un precio más bajo', async () => {
    await assertFails(
      setDoc(
        doc(db(CLIENTE), 'quotes', 'q1'),
        diagnosticoValido(CLIENTE, {
          diagnosticPrice: 1, subtotal: 2101, iva: 336.16, total: 2437.16,
        }),
      ),
    );
  });

  test('un cliente NO puede inventar viáticos', async () => {
    await assertFails(
      setDoc(
        doc(db(CLIENTE), 'quotes', 'q1'),
        diagnosticoValido(CLIENTE, {
          travelPrice: 0, subtotal: 8500, iva: 1360, total: 9860,
        }),
      ),
    );
  });

  test('un cliente NO puede mandar totales que no cuadran', async () => {
    await assertFails(
      setDoc(doc(db(CLIENTE), 'quotes', 'q1'), diagnosticoValido(CLIENTE, { total: 100 })),
    );
  });

  test('un cliente NO puede crear una cotización a nombre de otro', async () => {
    await assertFails(
      setDoc(doc(db(CLIENTE), 'quotes', 'q1'), diagnosticoValido(OTRO_CLIENTE)),
    );
  });

  test('un correctivo se crea en cero y en revisión', async () => {
    await assertSucceeds(
      setDoc(doc(db(CLIENTE), 'quotes', 'q1'), correctivoValido(CLIENTE)),
    );
  });

  test('un cliente NO puede ponerle precio a su propio correctivo', async () => {
    await assertFails(
      setDoc(
        doc(db(CLIENTE), 'quotes', 'q1'),
        correctivoValido(CLIENTE, {
          diagnosticPrice: 100, subtotal: 100, iva: 16, total: 116, status: 'generada',
        }),
      ),
    );
  });

  test('un cliente NO puede firmar como asesor al crear', async () => {
    await assertFails(
      setDoc(
        doc(db(CLIENTE), 'quotes', 'q1'),
        diagnosticoValido(CLIENTE, { elaboradoPor: 'Rosi' }),
      ),
    );
  });

  test('alguien sin sesión NO puede crear cotizaciones', async () => {
    const anonimo = env.unauthenticatedContext().firestore();
    await assertFails(setDoc(doc(anonimo, 'quotes', 'q1'), diagnosticoValido('x')));
  });
});

// ---------------------------------------------------------------- Leer

describe('Leer cotizaciones', () => {
  test('un cliente lee su propia cotización', async () => {
    await sembrar('q1', diagnosticoValido(CLIENTE));
    await assertSucceeds(getDoc(doc(db(CLIENTE), 'quotes', 'q1')));
  });

  test('un cliente NO puede leer la cotización de otro', async () => {
    await sembrar('q1', diagnosticoValido(OTRO_CLIENTE));
    await assertFails(getDoc(doc(db(CLIENTE), 'quotes', 'q1')));
  });

  test('un cliente NO puede listar todas las cotizaciones', async () => {
    await sembrar('q1', diagnosticoValido(OTRO_CLIENTE));
    await assertFails(getDocs(collection(db(CLIENTE), 'quotes')));
  });

  test('un cliente sí puede listar solo las suyas', async () => {
    await sembrar('q1', diagnosticoValido(CLIENTE));
    await assertSucceeds(
      getDocs(query(collection(db(CLIENTE), 'quotes'), where('ownerId', '==', CLIENTE))),
    );
  });

  test('un admin (Rosi) puede listar todas', async () => {
    await sembrar('q1', diagnosticoValido(CLIENTE));
    await sembrar('q2', diagnosticoValido(OTRO_CLIENTE));
    await assertSucceeds(getDocs(collection(db(ROSI), 'quotes')));
  });

  test('un admin puede pedir solo las pendientes y contar por estatus', async () => {
    await sembrar('q1', diagnosticoValido(CLIENTE));
    await sembrar('q2', correctivoValido(OTRO_CLIENTE));
    const quotes = collection(db(ROSI), 'quotes');
    const pendientes = await assertSucceeds(
      getDocs(query(quotes, where('status', '==', 'pendiente_asesor'))),
    );
    assert.equal(pendientes.size, 1);
    for (const [consulta, esperado] of [
      [quotes, 2],
      [query(quotes, where('status', '==', 'generada')), 1],
      [query(quotes, where('status', 'in', ['aceptada', 'confirmada'])), 0],
    ]) {
      const conteo = await assertSucceeds(getCountFromServer(consulta));
      assert.equal(conteo.data().count, esperado);
    }
  });

  test('un cliente NO puede contar ni pedir las pendientes de todos', async () => {
    await sembrar('q1', correctivoValido(OTRO_CLIENTE));
    const pendientes = query(
      collection(db(CLIENTE), 'quotes'), where('status', '==', 'pendiente_asesor'),
    );
    await assertFails(getDocs(pendientes));
    await assertFails(getCountFromServer(pendientes));
  });

  test('registrarse con el correo de Rosi NO da acceso de admin', async () => {
    await sembrar('q1', diagnosticoValido(OTRO_CLIENTE));
    const impostor = db('impostor', 'rosi.ifix@example.com');
    await assertFails(getDocs(collection(impostor, 'quotes')));
  });
});

// ---------------------------------------------------------- Actualizar

describe('Cambios de estatus', () => {
  test('el cliente acepta una cotización lista', async () => {
    await sembrar('q1', diagnosticoValido(CLIENTE));
    await assertSucceeds(
      updateDoc(doc(db(CLIENTE), 'quotes', 'q1'), {
        status: 'aceptada',
        updatedAt: serverTimestamp(),
      }),
    );
  });

  test('el cliente NO puede cambiar el total al aceptar', async () => {
    await sembrar('q1', diagnosticoValido(CLIENTE));
    await assertFails(
      updateDoc(doc(db(CLIENTE), 'quotes', 'q1'), {
        status: 'aceptada',
        total: 1,
        updatedAt: serverTimestamp(),
      }),
    );
  });

  test('el cliente NO puede aceptar algo que sigue en revisión', async () => {
    await sembrar('q1', correctivoValido(CLIENTE));
    await assertFails(
      updateDoc(doc(db(CLIENTE), 'quotes', 'q1'), {
        status: 'aceptada',
        updatedAt: serverTimestamp(),
      }),
    );
  });

  test('el cliente NO puede tocar la cotización de otro', async () => {
    await sembrar('q1', diagnosticoValido(OTRO_CLIENTE));
    await assertFails(
      updateDoc(doc(db(CLIENTE), 'quotes', 'q1'), {
        status: 'cancelada',
        updatedAt: serverTimestamp(),
      }),
    );
  });

  test('una cotización cancelada ya no se puede reactivar', async () => {
    await sembrar('q1', diagnosticoValido(CLIENTE, { status: 'cancelada' }));
    await assertFails(
      updateDoc(doc(db(CLIENTE), 'quotes', 'q1'), {
        status: 'aceptada',
        updatedAt: serverTimestamp(),
      }),
    );
  });
});

describe('Teléfono en los datos de ingreso', () => {
  const confirmar = async (extra) => {
    await sembrar('q1', diagnosticoValido(CLIENTE, { status: 'aceptada' }));
    return updateDoc(doc(db(CLIENTE), 'quotes', 'q1'), {
      status: 'confirmada',
      hospitalName: 'Hospital test',
      ingresoContact: 'Laura Méndez',
      ingresoAddress: 'Calle 1',
      ingresoArea: 'Imagenología',
      ingresoInstructions: 'Entrada por recepción',
      updatedAt: serverTimestamp(),
      ...extra,
    });
  };

  for (const telefonoContacto of ['4420000000', '+524420000000']) {
    test(`acepta ${telefonoContacto}`, async () => {
      await assertSucceeds(confirmar({ telefonoContacto }));
    });
  }

  test('la versión anterior de la app, sin el campo, sigue confirmando', async () => {
    await assertSucceeds(confirmar({}));
  });

  for (const [caso, telefonoContacto] of [
    ['con letras', '44200000ab'],
    ['con espacios', '442 000 0000'],
    ['con + en medio', '442+0000000'],
    ['de más de 20 caracteres', '4'.repeat(21)],
    ['vacío', ''],
    ['que no es texto', 4420000000],
  ]) {
    test(`rechaza un teléfono ${caso}`, async () => {
      await assertFails(confirmar({ telefonoContacto }));
    });
  }

  test('NO se puede poner al crear ni al aceptar', async () => {
    await assertFails(
      setDoc(
        doc(db(CLIENTE), 'quotes', 'q2'),
        diagnosticoValido(CLIENTE, { telefonoContacto: '4420000000' }),
      ),
    );
    await sembrar('q1', diagnosticoValido(CLIENTE));
    await assertFails(
      updateDoc(doc(db(CLIENTE), 'quotes', 'q1'), {
        status: 'aceptada',
        telefonoContacto: '4420000000',
        updatedAt: serverTimestamp(),
      }),
    );
  });
});

describe('Panel iFix', () => {
  const precioDeRosi = {
    diagnosticPrice: 10000,
    travelLabel: 'Viáticos Zona Centro',
    travelPrice: 2100,
    subtotal: 12100,
    iva: 1936,
    total: 14036,
    status: 'generada',
    elaboradoPor: 'Rosi (rosi.ifix@example.com)',
    updatedAt: serverTimestamp(),
  };

  test('Rosi le pone precio a un correctivo en revisión', async () => {
    await sembrar('q1', correctivoValido(CLIENTE));
    await assertSucceeds(updateDoc(doc(db(ROSI), 'quotes', 'q1'), precioDeRosi));
  });

  test('Rosi NO puede mandar totales que no cuadran', async () => {
    await sembrar('q1', correctivoValido(CLIENTE));
    await assertFails(
      updateDoc(doc(db(ROSI), 'quotes', 'q1'), { ...precioDeRosi, total: 1 }),
    );
  });

  test('Rosi NO puede cambiar el precio de una cotización ya aceptada', async () => {
    await sembrar('q1', diagnosticoValido(CLIENTE, { status: 'aceptada' }));
    await assertFails(updateDoc(doc(db(ROSI), 'quotes', 'q1'), precioDeRosi));
  });

  test('un cliente NO puede usar el permiso de asesor', async () => {
    await sembrar('q1', correctivoValido(CLIENTE));
    await assertFails(updateDoc(doc(db(CLIENTE), 'quotes', 'q1'), precioDeRosi));
  });

  test('nadie puede hacerse admin desde la app', async () => {
    await assertFails(setDoc(doc(db(CLIENTE), 'admins', CLIENTE), { nombre: 'Yo' }));
  });

  test('cada quien puede consultar solo si ÉL es admin', async () => {
    await assertSucceeds(getDoc(doc(db(ROSI), 'admins', ROSI)));
    await assertFails(getDoc(doc(db(CLIENTE), 'admins', ROSI)));
  });
});

describe('Folios', () => {
  test('el contador empieza en 1', async () => {
    await assertSucceeds(
      setDoc(doc(db(CLIENTE), 'contadores', 'DXTCHT181226'), { valor: 1 }),
    );
  });

  test('el contador NO puede saltar números', async () => {
    await env.withSecurityRulesDisabled(async (ctx) => {
      await setDoc(doc(ctx.firestore(), 'contadores', 'DXTCHT181226'), { valor: 1 });
    });
    await assertFails(
      updateDoc(doc(db(CLIENTE), 'contadores', 'DXTCHT181226'), { valor: 5 }),
    );
  });

  test('el contador sube de uno en uno', async () => {
    await env.withSecurityRulesDisabled(async (ctx) => {
      await setDoc(doc(ctx.firestore(), 'contadores', 'DXTCHT181226'), { valor: 1 });
    });
    await assertSucceeds(
      updateDoc(doc(db(CLIENTE), 'contadores', 'DXTCHT181226'), { valor: 2 }),
    );
  });
});
