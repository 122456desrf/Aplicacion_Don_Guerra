import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../modelos/modelos.dart';
import '../servicios/notificaciones_servicio.dart';

class AutenticacionProvider extends ChangeNotifier {
  final _db = Supabase.instance.client;
  List<Usuario> _usuarios = [];
  Usuario? _actual;

  Usuario? get actual => _actual;
  List<Usuario> get usuarios => List.unmodifiable(_usuarios);

  Usuario _desde(Map<String, dynamic> m) => Usuario(
        id: m['id'] as String,
        nombre: m['nombre'] as String,
        correo: m['correo'] as String,
        contrasena: '',
        rol: RolX.desdeBaseDeDatos(m['rol']),
        fechaRegistro: DateTime.parse(m['fecha_registro'] as String).toLocal(),
      );

  Future<void> _cargarPerfil() async {
    final uid = _db.auth.currentUser?.id;
    if (uid == null) return;
    final m = await _db.from('perfiles').select().eq('id', uid).single();
    _actual = _desde(m);
    try {
      await NotificacionesServicio.instancia.registrarDispositivo(_actual!.id);
    } catch (e) {
      debugPrint('No se pudo registrar el dispositivo para notificaciones: $e');
    }
    if (_actual!.rol == Rol.admin) await cargarUsuarios();
    notifyListeners();
  }

  /// Llamar en el splash para restaurar sesión guardada.
  Future<void> restaurarSesion() async {
    if (_db.auth.currentSession != null) {
      try { await _cargarPerfil(); } catch (e, st) {
        debugPrint('No se pudo restaurar el perfil: $e');
        debugPrint('$st');
        _actual = null;
      }
    }
  }

  Future<void> cargarUsuarios() async {
    final r = await _db.from('perfiles').select().order('fecha_registro');
    _usuarios = (r as List).map((e) => _desde(e)).toList();
    notifyListeners();
  }

  /// null = OK, o mensaje de error.
  Future<String?> iniciarSesion(String correo, String contrasena) async {
    try {
      await _db.auth.signInWithPassword(
        email: correo.trim().toLowerCase(),
        password: contrasena,
      );

      await _cargarPerfil();
      return null;
    } on AuthException catch (e) {
      debugPrint('ERROR SUPABASE AUTH: ${e.message}');
      return e.message;
    } catch (e, stack) {
      debugPrint('ERROR REAL DE LOGIN: $e');
      debugPrint('DETALLES DEL ERROR: $stack');
      return 'Error de conexión: $e';
    }
  }


  /// El rol se ignora: todos se registran como cliente (seguridad).
  Future<String?> registrar({
    required String nombre,
    required String correo,
    required String contrasena,
    required Rol rol,
  }) async {
    try {
      final res = await _db.auth.signUp(
        email: correo.trim().toLowerCase(),
        password: contrasena,
        data: {'nombre': nombre.trim()},
      );
      if (res.session == null) {
        return 'Revisa tu correo para confirmar la cuenta';
      }
      await _cargarPerfil();
      return null;
    } on AuthException catch (e) {
      return e.message.contains('already')
          ? 'Ya existe una cuenta con ese correo'
          : e.message;

    } catch (e) {
        debugPrint('REGISTRO ERROR: $e');
        return 'Error de conexión';
    }
  }

  /// Registra un artesano desde el panel de administración.
  Future<void> agregarArtesano({
    required String nombre,
    required String correo,
    required String contrasena,
  }) async {
    // Verificar que el usuario actual sea administrador.
    if (_actual?.rol != Rol.admin) {
      throw Exception(
        'Solo un administrador puede agregar artesanos',
      );
    }

    // Enviar los datos a la función segura de Supabase.
    final respuesta = await _db.functions.invoke(
      'admin-create-artisan',
      body: {
        'nombre': nombre.trim(),
        'correo': correo.trim().toLowerCase(),
        'contrasena': contrasena,
      },
    );

    if (respuesta.status < 200 || respuesta.status >= 300) {
      throw Exception('No se pudo crear el artesano');
    }

    // Actualizar la lista de usuarios.
    await cargarUsuarios();
  }

  /// Elimina una cuenta desde una Edge Function protegida en Supabase.
  /// La función valida que quien llama sea admin y evita borrar administradores.
  Future<void> eliminarUsuario(String idUsuario) async {
    if (_actual?.rol != Rol.admin) {
      throw Exception('Solo un administrador puede eliminar usuarios');
    }
    if (_actual?.id == idUsuario) {
      throw Exception('No puedes eliminar tu propia cuenta');
    }

    final respuesta = await _db.functions.invoke(
      'admin-delete-user',
      body: {'userId': idUsuario},
    );
    if (respuesta.status < 200 || respuesta.status >= 300) {
      throw Exception('No se pudo eliminar el usuario');
    }
    await cargarUsuarios();
  }

  Future<void> cerrarSesion() async {
    try { await NotificacionesServicio.instancia.quitarDispositivo(); } catch (e) { debugPrint('No se pudo quitar el token push: $e'); }
    await _db.auth.signOut();
    _actual = null;
    _usuarios = [];
    notifyListeners();
  }
}