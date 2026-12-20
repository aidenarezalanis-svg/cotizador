import 'package:intl/intl.dart';

NumberFormat _pesos(int decimales) => NumberFormat.currency(
    locale: 'es_MX', symbol: r'$', decimalDigits: decimales);

final _enteros = _pesos(0);
final _conCentavos = _pesos(2);

/// Todos los precios de la app: "$18,676 MXN". Con [decimales], para el
/// desglose, el PDF y el correo: "$18,676.00 MXN".
String formatoPrecio(double v, {bool decimales = false}) =>
    '${(decimales ? _conCentavos : _enteros).format(v)} MXN';
