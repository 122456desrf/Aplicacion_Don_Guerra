import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../pantallas/notificaciones/notificaciones_pantalla.dart';

class CampanaNotificaciones extends StatefulWidget {
  const CampanaNotificaciones({super.key});

  @override
  State<CampanaNotificaciones> createState() => _CampanaNotificacionesState();
}

class _CampanaNotificacionesState extends State<CampanaNotificaciones> {
  final _db = Supabase.instance.client;
  late Future<int> _pendientes;

  @override
  void initState() {
    super.initState();
    _pendientes = _contar();
  }

  Future<int> _contar() async {
    final r = await _db.from('notificaciones').select('id').eq('leida', false);
    return (r as List).length;
  }

  Future<void> _abrir() async {
    await Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => const NotificacionesPantalla()),
    );
    if (mounted) setState(() => _pendientes = _contar());
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<int>(
        future: _pendientes,
        builder: (context, snapshot) {
          final cantidad = snapshot.data ?? 0;
          return IconButton(
            tooltip: 'Notificaciones',
            onPressed: _abrir,
            icon: Badge(
              isLabelVisible: cantidad > 0,
              label: Text(cantidad > 99 ? '99+' : '$cantidad'),
              child: const Icon(Icons.notifications_outlined),
            ),
          );
        },
      );
}
