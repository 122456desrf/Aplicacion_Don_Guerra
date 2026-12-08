// LISTA de usuarios: cambiar rol, activar/desactivar y eliminar cuentas.
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../configuracion/tema_app.dart';
import '../../modelos/modelos.dart';
import '../../proveedores/autenticacion_provider.dart';
import '../../utilidades/formato.dart';
import '../../widgets_compartidos/animaciones.dart';
import '../../widgets_compartidos/boton_cerrar_sesion.dart';
import '../../widgets_compartidos/campana_notificaciones.dart';
import '../../widgets_compartidos/estado_vacio.dart';

class ListaUsuariosAdminPantalla extends StatelessWidget {
  const ListaUsuariosAdminPantalla({super.key});

  Future<void> _confirmarEliminar(BuildContext context, Usuario usuario) async {
    final auth = context.read<AutenticacionProvider>();
    final confirmar = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Eliminar usuario'),
        content: Text(
          '¿Deseas eliminar la cuenta de ${usuario.nombre}? Sus pedidos anteriores se conservarán sin vincularse a esa cuenta. Esta acción no se puede deshacer.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Eliminar'),
          ),
        ],
      ),
    );
    if (confirmar != true || !context.mounted) return;

    try {
      await auth.eliminarUsuario(usuario.id);
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Se eliminó la cuenta de ${usuario.nombre}')),
      );
    } catch (e) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('No se pudo eliminar: $e')),
      );
    }
  }

  Future<void> _accion(BuildContext context, Usuario u, String v) async {
    final auth = context.read<AutenticacionProvider>();
    final messenger = ScaffoldMessenger.of(context);
    if (v == 'eliminar') {
      await _confirmarEliminar(context, u);
      return;
    }
    try {
      switch (v) {
        case 'activo':
          await auth.actualizarUsuario(u.id, activo: !u.activo);
        case 'rol_cliente':
          await auth.actualizarUsuario(u.id, rol: Rol.cliente);
        case 'rol_artesano':
          await auth.actualizarUsuario(u.id, rol: Rol.artesano);
        case 'rol_admin':
          await auth.actualizarUsuario(u.id, rol: Rol.admin);
      }
      messenger.showSnackBar(
          const SnackBar(content: Text('Usuario actualizado')));
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text('No se pudo actualizar: $e')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AutenticacionProvider>();
    final usuarios = auth.usuarios;
    final yo = auth.actual?.id;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Usuarios'),
        actions: const [CampanaNotificaciones(), BotonCerrarSesion()],
      ),
      body: usuarios.isEmpty
          ? const EstadoVacio(
              icono: Icons.people_outline,
              titulo: 'No hay elementos',
              mensaje: 'Todavía no hay usuarios registrados.')
          : ListView.builder(
              padding: const EdgeInsets.all(16),
              itemCount: usuarios.length,
              itemBuilder: (_, i) {
                final u = usuarios[i];
                final (Color color, IconData icono) = switch (u.rol) {
                  Rol.admin => (colorTalavera, Icons.admin_panel_settings),
                  Rol.artesano => (colorOcre, Icons.handyman),
                  Rol.cliente => (colorTurquesa, Icons.shopping_bag),
                };
                return Aparicion(
                  retraso: Aparicion.escalon(i),
                  child: Container(
                    margin: const EdgeInsets.only(bottom: 12),
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(18),
                      boxShadow: [
                        BoxShadow(
                          color: colorMarronOscuro.withValues(alpha: 0.07),
                          blurRadius: 14,
                          offset: const Offset(0, 5),
                        ),
                      ],
                    ),
                    child: Row(
                      children: [
                        CircleAvatar(
                          radius: 24,
                          backgroundColor: color.withValues(alpha: 0.16),
                          child: Icon(icono, color: color),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(u.nombre,
                                  style: const TextStyle(
                                      fontWeight: FontWeight.w800,
                                      color: colorMarronOscuro)),
                              Text(u.correo,
                                  style: const TextStyle(
                                      fontSize: 12.5, color: colorMarron)),
                              if (u.telefono != null && u.telefono!.isNotEmpty)
                                Text('Tel. ${u.telefono}',
                                    style: const TextStyle(
                                        fontSize: 11.5, color: colorMarron)),
                              Text('Registro: ${fechaCorta(u.fechaRegistro)}',
                                  style: const TextStyle(
                                      fontSize: 11.5,
                                      color: colorMarronClaro)),
                            ],
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 10, vertical: 5),
                          decoration: BoxDecoration(
                            color: color.withValues(alpha: 0.14),
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Text(u.rol.nombre,
                              style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w800,
                                  color: color)),
                        ),
                        if (!u.activo)
                          const Padding(
                            padding: EdgeInsets.only(left: 6),
                            child: Text('Inactivo',
                                style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w800,
                                    color: colorRosaMexicano)),
                          ),
                        if (u.id != yo)
                          PopupMenuButton<String>(
                            tooltip: 'Opciones de usuario',
                            onSelected: (v) => _accion(context, u, v),
                            itemBuilder: (_) => [
                              if (u.rol != Rol.cliente)
                                const PopupMenuItem(
                                    value: 'rol_cliente',
                                    child: Text('Cambiar a Cliente')),
                              if (u.rol != Rol.artesano)
                                const PopupMenuItem(
                                    value: 'rol_artesano',
                                    child: Text('Cambiar a Artesano')),
                              if (u.rol != Rol.admin)
                                const PopupMenuItem(
                                    value: 'rol_admin',
                                    child: Text('Cambiar a Administrador')),
                              PopupMenuItem(
                                  value: 'activo',
                                  child: Text(u.activo
                                      ? 'Desactivar cuenta'
                                      : 'Activar cuenta')),
                              if (u.rol != Rol.admin)
                                const PopupMenuItem(
                                    value: 'eliminar',
                                    child: Text('Eliminar cuenta')),
                            ],
                          ),
                      ],
                    ),
                  ),
                );
              },
            ),
    );
  }
}
