import 'package:flutter/material.dart';

import '../models/modelos.dart';

// ---------------------------------------------------------------------------
// Catálogo de servicios de diagnóstico
// PRECIOS DE EJEMPLO para la demo: reemplazar precioBase, la tabla de viáticos,
// la vigencia y las condiciones de pago con los datos reales de iFix.
// ---------------------------------------------------------------------------
const bool catalogoPreciosDemo = true;
const double ivaTasa = 0.16;
const int vigenciaDias = 15;
const String condicionesPago = 'Pago anticipado';

// Datos de la empresa para el PDF. DE EJEMPLO: reemplazar con los reales.
const String empresaNombre = 'iFix Medical Solutions';
const String empresaUbicacion = 'El Marqués, Querétaro';
const String empresaRfc = 'RFC por definir';
const String garantiaServicio = 'Según la política de garantías de iFix';
const List<String> cuentasBancarias = [
  'MXN · Banco por definir · CLABE por definir',
  'USD · Banco por definir · Cuenta por definir',
];

const List<Modalidad> modalidades = [
  Modalidad(
    id: 'resonancia',
    label: 'Resonancia',
    subtitle: 'RM 1.5T / 3T',
    icon: Icons.blur_circular,
    folioCode: 'MR',
    catalogCode: 'DX-MR-01',
    concepto: 'Diagnóstico Resonancia (DX-MR-01)',
    precioBase: 12500,
    precioPreventivo: 18500,
    autoQuote: true,
    defaultEquipo: 'Resonador magnético 1.5T',
    defaultMarca: 'Siemens Healthineers',
    defaultModelo: 'MAGNETOM Altea',
    defaultFalla:
        'Alarma en sistema de enfriamiento de helio y caída intermitente de gradiente.',
  ),
  Modalidad(
    id: 'tomografia',
    label: 'Tomografía',
    subtitle: 'TAC multicorte',
    icon: Icons.donut_large,
    folioCode: 'TC',
    catalogCode: 'DX-TC-01',
    concepto: 'Diagnóstico Tomografía (DX-TC-01)',
    precioBase: 8500,
    precioPreventivo: 14000,
    autoQuote: true,
    defaultEquipo: 'Tomógrafo multicorte',
    defaultMarca: 'Siemens Healthineers',
    defaultModelo: 'SOMATOM go.Top',
    defaultFalla:
        'Falla en calibración de tubo de rayos X; error E-402 al iniciar corte helicoidal.',
  ),
  Modalidad(
    id: 'mastografia',
    label: 'Mastografía',
    subtitle: 'Digital / 3D',
    icon: Icons.monitor_heart,
    folioCode: 'MG',
    catalogCode: 'DX-MG-01',
    concepto: 'Diagnóstico Mastografía (DX-MG-01)',
    precioBase: 5400,
    precioPreventivo: 7800,
    autoQuote: true,
    defaultEquipo: 'Mastógrafo digital 3D',
    defaultMarca: 'Hologic',
    defaultModelo: 'Selenia Dimensions',
    defaultFalla:
        'Error de calibración en paleta de compresión y artefacto lineal en detector.',
  ),
  Modalidad(
    id: 'rayos_x',
    label: 'Rayos X',
    subtitle: 'Fijo o portátil',
    icon: Icons.settings_accessibility,
    folioCode: 'RX',
    catalogCode: 'DX-RX-01',
    concepto: 'Diagnóstico Rayos X (DX-RX-01)',
    precioBase: 3800,
    precioPreventivo: 5200,
    autoQuote: true,
    defaultEquipo: 'Sistema de Rayos X digital',
    defaultMarca: 'GE HealthCare',
    defaultModelo: 'Definium 656',
    defaultFalla:
        'Disparo intermitente en consola de alta tensión y pérdida de sincronía con bucky.',
  ),
  Modalidad(
    id: 'medicina_nuclear',
    label: 'Medicina nuclear',
    subtitle: 'SPECT / PET-CT',
    icon: Icons.science,
    folioCode: 'MN',
    catalogCode: 'DX-MN-01',
    concepto: 'Diagnóstico Medicina nuclear (DX-MN-01)',
    precioBase: 14200,
    precioPreventivo: 16500,
    autoQuote: true,
    defaultEquipo: 'Cámara Gamma SPECT-CT',
    defaultMarca: 'GE HealthCare',
    defaultModelo: 'Discovery NM/CT 670',
    defaultFalla:
        'Desviación de uniformidad en cabezal detector 1 durante control de calidad.',
  ),
  Modalidad(
    id: 'densitometria',
    label: 'Densitometría',
    subtitle: 'DXA ósea',
    icon: Icons.accessibility_new,
    folioCode: 'DE',
    catalogCode: 'DX-DE-01',
    concepto: 'Diagnóstico Densitometría (DX-DE-01)',
    precioBase: 4200,
    precioPreventivo: 6000,
    autoQuote: true,
    defaultEquipo: 'Densitómetro óseo DXA',
    defaultMarca: 'GE HealthCare',
    defaultModelo: 'Lunar Prodigy',
    defaultFalla:
        'Error de calibración diaria con phantom y ruido en el detector durante el barrido.',
  ),
  Modalidad(
    id: 'otro',
    label: 'Otro',
    subtitle: 'Cotización manual',
    icon: Icons.more_horiz,
    folioCode: 'OT',
    catalogCode: 'DX-OT-01',
    concepto: 'Evaluación especial por asesor iFix',
    precioBase: 0,
    precioPreventivo: 0,
    autoQuote: false,
    defaultEquipo: 'Arco en C quirúrgico',
    defaultMarca: 'Philips',
    defaultModelo: 'Zenition 70',
    defaultFalla: 'Falla de encendido en monitor principal y pérdida de señal.',
  ),
];

const List<SeccionCotizacion> secciones = [
  SeccionCotizacion(
    id: 'diagnostico',
    title: 'Diagnóstico',
    description: 'Revisión técnica en sitio con cotización inmediata',
    icon: Icons.medical_services_outlined,
    folioPrefix: 'DX',
    disponible: true,
  ),
  SeccionCotizacion(
    id: 'correctivo',
    title: 'Correctivo',
    description: 'Reparación de fallas y reemplazo de piezas',
    icon: Icons.handyman_outlined,
    folioPrefix: 'MC',
    disponible: true,
    proximamente:
        'El mantenimiento correctivo requiere primero un diagnóstico en sitio para validar refacciones y horas de ingeniería.',
  ),
  SeccionCotizacion(
    id: 'preventivo',
    title: 'Preventivo',
    description: 'Calibración y mantenimiento programado',
    icon: Icons.event_available_outlined,
    folioPrefix: 'MP',
    disponible: true,
    proximamente:
        'El cotizador de mantenimiento preventivo estará disponible próximamente. Puedes iniciar con un diagnóstico.',
  ),
  SeccionCotizacion(
    id: 'refacciones',
    title: 'Refacciones',
    description: 'Tubos, tarjetas y componentes OEM',
    icon: Icons.build_outlined,
    folioPrefix: 'RF',
    disponible: false,
    proximamente:
        'El catálogo de tubos de rayos X, detectores y refacciones OEM llegará en la siguiente versión.',
  ),
  SeccionCotizacion(
    id: 'poliza',
    title: 'Póliza',
    description: 'Cobertura anual y atención prioritaria',
    icon: Icons.verified_user_outlined,
    folioPrefix: 'PZ',
    disponible: false,
    proximamente:
        'Las pólizas anuales se activan tras una inspección diagnóstica inicial del equipo.',
  ),
  SeccionCotizacion(
    id: 'equipos',
    title: 'Equipos',
    description: 'Venta e instalación de equipos',
    icon: Icons.inventory_2_outlined,
    folioPrefix: 'EQ',
    disponible: false,
    proximamente:
        'El inventario en línea de equipos de imagenología llegará pronto.',
  ),
];

SeccionCotizacion seccionPorId(String id) =>
    secciones.firstWhere((s) => s.id == id, orElse: () => secciones.first);

bool esPreventivo(String servicio) => servicio == 'preventivo';

/// Correctivo: el precio varía según la falla, así que lo cotiza un asesor.
bool esCorrectivo(String servicio) => servicio == 'correctivo';

/// true si el servicio genera cotización automática para esa modalidad.
bool cotizaAutomatico(Modalidad m, String servicio) =>
    m.autoQuote && !esCorrectivo(servicio);

/// Prefijo de la partida en el catálogo.
String _prefijoPartida(String servicio) => switch (servicio) {
      'preventivo' => 'MP-',
      'correctivo' => 'MC-',
      _ => 'DX-',
    };

String nombreServicio(String servicio) => switch (servicio) {
      'preventivo' => 'Mantenimiento preventivo',
      'correctivo' => 'Mantenimiento correctivo',
      _ => 'Diagnóstico',
    };

/// Precio de catálogo según el servicio (diagnóstico o preventivo).
double precioServicio(Modalidad m, String servicio) =>
    esPreventivo(servicio) ? m.precioPreventivo : m.precioBase;

/// Código de partida: DX-TC-01 para diagnóstico, MP-TC-01 para preventivo.
String codigoServicio(Modalidad m, String servicio) =>
    m.catalogCode.replaceFirst('DX-', _prefijoPartida(servicio));

String conceptoServicio(Modalidad m, String servicio) {
  if (!m.autoQuote) return m.concepto;
  return '${nombreServicio(servicio)} ${m.label} (${codigoServicio(m, servicio)})';
}

/// Nombre del equipo según la modalidad (así no hay que preguntarlo).
String equipoGenerico(Modalidad m) => switch (m.id) {
      'resonancia' => 'Resonador magnético',
      'tomografia' => 'Tomógrafo',
      'mastografia' => 'Mastógrafo',
      'rayos_x' => 'Equipo de Rayos X',
      'medicina_nuclear' => 'Equipo de Medicina nuclear',
      'densitometria' => 'Densitómetro óseo',
      _ => '',
    };

/// Marcas de equipo médico para el buscador (las más comunes primero).
const List<String> marcasEquipo = [
  'Siemens Healthineers',
  'GE HealthCare',
  'Philips',
  'Canon Medical',
  'Hologic',
  'Fujifilm',
  'Toshiba',
  'Hitachi',
  'Samsung',
  'Mindray',
  'Carestream',
  'Agfa',
  'Shimadzu',
  'Konica Minolta',
  'United Imaging',
  'Esaote',
  'Planmed',
  'Neusoft',
  'Mediso',
  'Spectrum Dynamics',
];

/// Síntomas comunes para describir la falla con un toque.
const List<String> sintomasFrecuentes = [
  'No enciende',
  'Muestra un código de error',
  'Imagen con artefactos o ruido',
  'Falla intermitente',
  'Ruido o vibración extraña',
  'Se detiene a mitad del estudio',
];

Modalidad modalidadPorId(String id) =>
    modalidades.firstWhere((m) => m.id == id, orElse: () => modalidades[1]);

// ---------------------------------------------------------------------------
// Cálculo de la cotización
// ---------------------------------------------------------------------------

/// Quita acentos y pasa a minúsculas.
String normalizar(String s) {
  const de = 'áàäâéèëêíìïîóòöôúùüûñÁÀÄÂÉÈËÊÍÌÏÎÓÒÖÔÚÙÜÛÑ';
  const a = 'aaaaeeeeiiiioooouuuunAAAAEEEEIIIIOOOOUUUUN';
  final b = StringBuffer();
  for (final ch in s.split('')) {
    final i = de.indexOf(ch);
    b.write(i >= 0 ? a[i] : ch);
  }
  return b.toString().toLowerCase();
}

Viaticos calcularViaticos(String ciudad) {
  final c = normalizar(ciudad);
  bool tiene(List<String> xs) => xs.any(c.contains);

  if (tiene(['cdmx', 'ciudad de mexico', 'estado de mexico', 'edo. mex',
      'naucalpan', 'tlalnepantla'])) {
    return const Viaticos('Viáticos CDMX', 1200);
  }
  if (tiene(['toluca', 'cuernavaca', 'puebla', 'pachuca', 'queretaro'])) {
    return const Viaticos('Viáticos Zona Centro', 2100);
  }
  if (tiene(['guadalajara', 'jalisco', 'monterrey', 'nuevo leon', 'leon',
      'guanajuato'])) {
    return const Viaticos('Viáticos Regionales', 3200);
  }
  return const Viaticos('Viáticos Foráneos', 3900);
}

double _redondear(double v) => (v * 100).roundToDouble() / 100;

Totales calcularTotales(Modalidad m, String ciudad,
    {String servicio = 'diagnostico'}) {
  if (!cotizaAutomatico(m, servicio)) {
    final c = ciudad.trim().isEmpty ? 'Por definir' : ciudad.trim();
    return Totales(
      precioDiagnostico: 0,
      viaticosLabel: 'Viáticos ($c)',
      viaticos: 0,
      subtotal: 0,
      iva: 0,
      total: 0,
    );
  }
  final v = calcularViaticos(ciudad);
  final precio = precioServicio(m, servicio);
  final subtotal = precio + v.precio;
  final iva = _redondear(subtotal * ivaTasa);
  return Totales(
    precioDiagnostico: precio,
    viaticosLabel: v.label,
    viaticos: v.precio,
    subtotal: subtotal,
    iva: iva,
    total: _redondear(subtotal + iva),
  );
}

// ---------------------------------------------------------------------------
// Folio: [servicio][modalidad][siglas del hospital][DDMMYY]
// Ej. DXTCCARG171226. Si se repite el mismo día: DXTCCARG171226-2.
// (Regla provisional; ajustar cuando iFix confirme el formato.)
// ---------------------------------------------------------------------------
const _palabrasVacias = {
  'de', 'del', 'la', 'las', 'el', 'los', 'y', 'e', 'en', 'a', 'por', 'para', 'con',
};

/// Siglas del hospital: inicial de hasta 4 palabras significativas.
/// "Hospital San Ángel Inn" → "HSAI".
String siglasHospital(String nombre) {
  final palabras = normalizar(nombre)
      .replaceAll(RegExp(r'[^a-z0-9 ]'), ' ')
      .split(' ')
      .where((p) => p.isNotEmpty && !_palabrasVacias.contains(p))
      .toList();
  final siglas = palabras.take(4).map((p) => p[0]).join().toUpperCase();
  return siglas.isEmpty ? 'CLI' : siglas;
}

String fechaFolio(DateTime d) {
  String dos(int n) => n.toString().padLeft(2, '0');
  return '${dos(d.day)}${dos(d.month)}${dos(d.year % 100)}';
}

String folioBase({
  required String servicio,
  required Modalidad modalidad,
  required String hospital,
  required DateTime fecha,
}) =>
    '$servicio${modalidad.folioCode}${siglasHospital(hospital)}${fechaFolio(fecha)}';

/// Primer folio del día sin sufijo; los siguientes con -2, -3...
String folioConConsecutivo(String base, int n) => n <= 1 ? base : '$base-$n';
