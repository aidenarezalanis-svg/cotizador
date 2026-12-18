/// Base de Firestore con nombre que creó AI Studio (no es la "(default)").
/// `flutterfire configure` no la incluye, por eso vive aquí.
const String firestoreDatabaseId =
    'ai-studio-02160c03-ef65-4701-b003-851938c01fdf';

/// Correos del equipo interno de iFix que ven el Panel iFix.
/// Mantener igual a la función isAdmin() de firestore.rules.
const List<String> correosAdmin = [
  'rosi.ifix@example.com',
  'oscar.ifix@example.com',
];

bool esCorreoAdmin(String? correo) =>
    correo != null && correosAdmin.contains(correo.trim().toLowerCase());
