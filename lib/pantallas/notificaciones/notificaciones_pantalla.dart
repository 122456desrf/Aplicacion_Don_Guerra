// Lista de notificaciones: título, mensaje, fecha y estado de lectura.
// Permite marcarlas como leídas y abrir el pedido relacionado.
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../configuracion/tema_app.dart';
import '../../modelos/modelos.dart';
import '../../proveedores/autenticacion_provider.dart';
import '../../proveedores/pedidos_provider.dart';
import '../../utilidades/formato.dart';
import '../../widgets_compartidos/estado_vacio.dart';
import '../artesano/actualizar_pedido_pantalla.dart';
import '../cliente/seguimiento_pedido_pantalla.dart';

class NotificacionesPantalla extends StatefulWidget {
  const NotificacionesPantalla({super.key});

  @override
  State<NotificacionesPantalla> createState() => _NotificacionesPantallaState();
}

class _NotificacionesPantallaState extends State<NotificacionesPantalla> {
  final _db = Supabase.instance.client;
  late Future<List<Map<String, dynamic>>> _carga;

  @override
  void initState() {
    super.initState();
    _carga = _obtener();
  }

  Future<List<Map<String, dynamic>>> _obtener() async {
    final datos = await _db
        .from('notificaciones')
        .select('id, titulo, mensaje, tipo, referencia_id, leida, creado_en')
        .order('creado_en', ascending: false)
        .limit(100);
    return (datos as List).cast<Map<String, dynamic>>();
  }

  void _recargar() => setState(() => _carga = _obtener());

  Future<void> _marcarLeida(String id) async {
    await _db.from('notificaciones').update({'leida': true}).eq('id', id);
  }

  Future<void> _marcarTodas() async {
    await _db.from('notificaciones').update({'leida': true}).eq('leida', false);
    if (mounted) _recargar();
  }

  Future<void> _abrir(Map<String, dynamic> n) async {
    final messenger = ScaffoldMessenger.of(context);
    final pedidos = context.read<PedidosProvider>();
    final rol = context.read<AutenticacionProvider>().actual?.rol;
    final nav = Navigator.of(context);

    if (n['leida'] != true) {
      await _marcarLeida(n['id'].toString());
      if (mounted) _recargar();
    }

    final tipo = n['tipo']?.toString() ?? '';
    final ref = int.tryParse(n['referencia_id']?.toString() ?? '');
    final esDePedido = tipo.startsWith('pedido') || tipo == 'cotizacion';
    if (ref == null || !esDePedido) return;

    await pedidos.cargar();
    if (pedidos.porId(ref) == null) {
      messenger.showSnackBar(
          const SnackBar(content: Text('Ese pedido ya no está disponible')));
      return;
    }
    nav.push(MaterialPageRoute(
      builder: (_) => rol == Rol.cliente
          ? SeguimientoPedidoPantalla(pedidoId: ref)
          : ActualizarPedidoPantalla(pedidoId: ref),
    ));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Notificaciones'),
        actions: [
          IconButton(
            tooltip: 'Marcar todas como leídas',
            icon: const Icon(Icons.done_all),
            onPressed: _marcarTodas,
          ),
        ],
      ),
      body: FutureBuilder<List<Map<String, dynamic>>>(
        future: _carga,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return const Center(
                child: Text('No se pudieron cargar las notificaciones.'));
          }
          final lista = snapshot.data ?? [];
          if (lista.isEmpty) {
            return const EstadoVacio(
              icono: Icons.notifications_none,
              titulo: 'No hay elementos',
              mensaje: 'Todavía no tienes notificaciones.',
            );
          }
          return RefreshIndicator(
            onRefresh: () async => _recargar(),
            child: ListView.separated(
              padding: const EdgeInsets.all(16),
              itemCount: lista.length,
              separatorBuilder: (_, __) => const SizedBox(height: 8),
              itemBuilder: (context, index) {
                final n = lista[index];
                final leida = n['leida'] == true;
                final fecha = DateTime.tryParse(n['creado_en']?.toString() ?? '');
                return Card(
                  child: ListTile(
                    leading: Icon(
                      leida ? Icons.notifications_none : Icons.notifications_active,
                      color: leida ? Colors.grey : colorTerracota,
                    ),
                    title: Text(n['titulo']?.toString() ?? 'Don Guerra',
                        style: TextStyle(
                            fontWeight:
                                leida ? FontWeight.normal : FontWeight.bold)),
                    subtitle: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(n['mensaje']?.toString() ?? ''),
                        if (fecha != null)
                          Text(fechaHora(fecha.toLocal()),
                              style: const TextStyle(
                                  fontSize: 12, color: colorMarronClaro)),
                      ],
                    ),
                    isThreeLine: fecha != null,
                    trailing: leida
                        ? null
                        : const Icon(Icons.circle, size: 9, color: colorTerracota),
                    onTap: () => _abrir(n),
                  ),
                );
              },
            ),
          );
        },
      ),
    );
  }
}
