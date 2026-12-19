import '../models/modelos.dart';
import 'catalogo.dart';

/// Filtros rápidos del Panel, en el orden en que se muestran.
enum FiltroPanel {
  porCotizar('Por cotizar'),
  esperando('Esperando al cliente'),
  confirmadas('Confirmadas'),
  canceladas('Canceladas'),
  todas('Todas');

  const FiltroPanel(this.nombre);
  final String nombre;

  bool incluye(Cotizacion c) => switch (this) {
        porCotizar => c.status == Estatus.pendienteAsesor,
        esperando => c.status == Estatus.generada,
        confirmadas =>
          c.status == Estatus.aceptada || c.status == Estatus.confirmada,
        canceladas => c.status == Estatus.cancelada,
        todas => true,
      };
}

Map<FiltroPanel, int> contarPorFiltro(List<Cotizacion> lista) => {
      for (final f in FiltroPanel.values) f: lista.where(f.incluye).length,
    };

/// Confirmada en el mes de [ahora], según su último cambio.
bool confirmadaEnElMes(Cotizacion c, DateTime ahora) {
  final d = c.actualizada ?? c.creada;
  return FiltroPanel.confirmadas.incluye(c) &&
      d.year == ahora.year &&
      d.month == ahora.month;
}

/// Primero las pendientes, de la que más espera a la más nueva; después las
/// demás, de la más nueva a la más antigua.
List<Cotizacion> ordenarParaAdmin(Iterable<Cotizacion> lista) {
  final pendientes = lista.where(FiltroPanel.porCotizar.incluye).toList()
    ..sort((a, b) => a.creada.compareTo(b.creada));
  final demas = lista.where((c) => !FiltroPanel.porCotizar.incluye(c)).toList()
    ..sort((a, b) => b.creada.compareTo(a.creada));
  return [...pendientes, ...demas];
}

/// Cada palabra de [busqueda] debe aparecer en algún dato, sin importar
/// acentos ni mayúsculas.
bool coincideBusqueda(Cotizacion c, String busqueda) {
  final texto = normalizar([
    c.folio,
    c.hospitalName,
    c.city,
    c.ingresoContact ?? '',
    c.notificationEmail,
    c.brand,
    c.model,
    c.equipmentName,
    c.modalityLabel,
  ].join('\n'));
  return normalizar(busqueda.trim()).split(RegExp(r'\s+')).every(texto.contains);
}

/// Junta las pendientes (completas) con las recientes, sin repetir ninguna.
List<Cotizacion> unirConPendientes(
        List<Cotizacion> pendientes, List<Cotizacion> recientes) =>
    [
      ...pendientes,
      ...recientes.where((c) => !FiltroPanel.porCotizar.incluye(c)),
    ];

bool mismoHospital(Cotizacion c, String hospital) =>
    normalizar(c.hospitalName.trim()) == normalizar(hospital.trim());

/// Acciones del detalle que dependen del estado. "Copiar folio" y "Ver más de
/// este hospital" están siempre.
enum AccionDetalle { cotizar, verPdf, reenviarCorreo }

Set<AccionDetalle> accionesDe(Cotizacion c) => switch (c.status) {
      Estatus.pendienteAsesor => {AccionDetalle.cotizar},
      Estatus.generada => {AccionDetalle.verPdf, AccionDetalle.reenviarCorreo},
      Estatus.aceptada || Estatus.confirmada => {AccionDetalle.verPdf},
      // Cancelada antes de tener precio: no hay PDF que ver.
      _ => {if (!c.esManual) AccionDetalle.verPdf},
    };

final _telefono = RegExp(r'[+(]?\d[\d\s().-]{6,}\d');

/// Teléfonos escritos dentro de un texto libre ("Laura, 777 123 4567").
List<String> telefonosEn(String texto) => [
      for (final m in _telefono.allMatches(texto))
        if (soloDigitos(m[0]!).length case >= 8 && <= 13) m[0]!,
    ];

/// Deja el teléfono como lo necesita un enlace tel:.
String soloDigitos(String telefono) =>
    telefono.replaceAll(RegExp(r'\D'), '');

/// Números de las tarjetas de arriba del Panel.
class ResumenPanel {
  const ResumenPanel({
    required this.porCotizar,
    required this.masAntigua,
    required this.esperando,
    required this.confirmadasMes,
    required this.montoMes,
  });

  /// [esperando]: el conteo de Firestore, si [todas] no está completa.
  factory ResumenPanel.de(List<Cotizacion> todas,
      {required DateTime ahora, int? esperando}) {
    final pendientes =
        ordenarParaAdmin(todas.where(FiltroPanel.porCotizar.incluye));
    final delMes = todas.where((c) => confirmadaEnElMes(c, ahora));
    return ResumenPanel(
      porCotizar: pendientes.length,
      masAntigua: pendientes.isEmpty ? null : pendientes.first.creada,
      esperando:
          esperando ?? todas.where(FiltroPanel.esperando.incluye).length,
      confirmadasMes: delMes.length,
      montoMes: delMes.fold(0, (suma, c) => suma + c.total),
    );
  }

  final int porCotizar;

  /// Llegada de la pendiente que más lleva esperando.
  final DateTime? masAntigua;
  final int esperando;
  final int confirmadasMes;
  final double montoMes;
}

/// "hace 5 min", "hace 3 h", "hace 2 días".
String haceCuanto(DateTime desde, {required DateTime ahora}) {
  final t = ahora.difference(desde);
  if (t.inMinutes < 1) return 'hace un momento';
  if (t.inHours < 1) return 'hace ${t.inMinutes} min';
  if (t.inDays < 1) return 'hace ${t.inHours} h';
  return t.inDays == 1 ? 'hace 1 día' : 'hace ${t.inDays} días';
}
