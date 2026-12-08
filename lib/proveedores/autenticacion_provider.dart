import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../modelos/modelos.dart';
import '../servicios/notificaciones_servicio.dart';

/// La cuenta existe pero el administrador la desactivó.
class CuentaDesactivadaException implements Exception {
  @override
  String toString() => 'Tu cuenta está desactivada. Contacta al administrador.';
}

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
        telefono: m['telefono'] as String?,
        rol: RolX.desdeBaseDeDatos(m['rol']),
        activo: (m['activo'] as bool?) ?? true,
        fechaRegistro: DateTime.parse(m['fecha_registro'] as String).toLocal(),
      );

  Future<void> _cargarPerfil() async {
    final uid = _db.auth.currentUser?.id;
    if (uid == null) return;
    final m = await _db.from('perfiles').select().eq('id', uid).single();
    if (m['activo'] == false) {
      await _db.auth.signOut();
      throw CuentaDesactivadaException();
    }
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
    } on CuentaDesactivadaException catch (e) {
      return e.toString();
    } catch (e, stack) {
      debugPrint('ERROR REAL DE LOGIN: $e');
      debugPrint('DETALLES DEL ERROR: $stack');
      return 'Error de conexión: $e';
    }
  }


  /// Toda cuenta pública se crea como cliente (el trigger del servidor lo
  /// fuerza). La contraseña la guarda Supabase Auth como hash, nunca en claro.
  Future<String?> registrar({
    required String nombre,
    required String apellidos,
    required String correo,
    required String telefono,
    required String contrasena,
  }) async {
    try {
      final res = await _db.auth.signUp(
        email: correo.trim().toLowerCase(),
        password: contrasena,
        data: {
          'nombre': '${nombre.trim()} ${apellidos.trim()}'.trim(),
          'telefono': telefono.trim(),
        },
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

  /// El usuario edita sus propios datos. Pasa por una función del servidor
  /// que solo toca nombre y teléfono (nunca el rol).
  Future<String?> actualizarPerfil({
    required String nombre,
    required String telefono,
  }) async {
    try {
      await _db.rpc('dg_actualizar_mi_perfil',
          params: {'p_nombre': nombre.trim(), 'p_telefono': telefono.trim()});
      final uid = _db.auth.currentUser?.id;
      if (uid != null) {
        final m = await _db.from('perfiles').select().eq('id', uid).single();
        _actual = _desde(m);
        notifyListeners();
      }
      return null;
    } on PostgrestException catch (e) {
      return e.message;
    } catch (e) {
      return 'No se pudo guardar: $e';
    }
  }

  /// Verifica la contraseña actual y luego aplica la nueva.
  Future<String?> cambiarContrasena({
    required String actual,
    required String nueva,
  }) async {
    final correo = _actual?.correo;
    if (correo == null) return 'Sesión no válida';
    try {
      await _db.auth.signInWithPassword(email: correo, password: actual);
    } on AuthException {
      return 'La contraseña actual no es correcta';
    } catch (_) {
      return 'Error de conexión';
    }
    try {
      await _db.auth.updateUser(UserAttributes(password: nueva));
      return null;
    } on AuthException catch (e) {
      return e.message;
    } catch (_) {
      return 'No se pudo cambiar la contraseña';
    }
  }

  /// Administración: cambia el rol y/o activa o desactiva una cuenta.
  Future<void> actualizarUsuario(String idUsuario,
      {Rol? rol, bool? activo}) async {
    if (_actual?.rol != Rol.admin) {
      throw Exception('Solo un administrador puede modificar usuarios');
    }
    final u = _usuarios.firstWhere((x) => x.id == idUsuario);
    await _db.rpc('dg_admin_actualizar_usuario', params: {
      'p_id': idUsuario,
      'p_rol': (rol ?? u.rol).valorBd,
      'p_activo': activo ?? u.activo,
    });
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