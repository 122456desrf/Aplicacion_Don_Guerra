// Modelo de datos: Usuario.
// La contraseña NO se guarda aquí: la gestiona Supabase Auth (hash bcrypt).
import 'rol.dart';

class Usuario {
  final String id;
  final String nombre;
  final String correo;
  final String? telefono;
  final Rol rol;
  final bool activo;
  final DateTime fechaRegistro;

  const Usuario({
    required this.id,
    required this.nombre,
    required this.correo,
    this.telefono,
    required this.rol,
    this.activo = true,
    required this.fechaRegistro,
  });
}
