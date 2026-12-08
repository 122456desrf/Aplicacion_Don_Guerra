// Roles de usuario: administrador, artesano y cliente.

enum Rol { admin, artesano, cliente }

extension RolX on Rol {
  String get nombre => switch (this) {
        Rol.admin => 'Administrador',
        Rol.artesano => 'Artesano',
        Rol.cliente => 'Cliente',
      };

  /// Valor guardado en public.perfiles.rol.
  String get valorBd => switch (this) {
        Rol.admin => 'admin',
        Rol.artesano => 'artesano',
        Rol.cliente => 'cliente',
      };

  /// Convierte valores habituales de Supabase sin depender de mayúsculas
  /// o de que el panel guarde 'admin' o 'administrador'.
  static Rol desdeBaseDeDatos(Object? valor) {
    final texto = (valor ?? '').toString().trim().toLowerCase();
    return switch (texto) {
      'admin' || 'administrador' || 'administrator' => Rol.admin,
      'artesano' || 'artisan' || 'maker' => Rol.artesano,
      'cliente' || 'client' || 'customer' => Rol.cliente,
      _ => throw FormatException('Rol no reconocido en perfiles.rol: "$valor"'),
    };
  }
}
