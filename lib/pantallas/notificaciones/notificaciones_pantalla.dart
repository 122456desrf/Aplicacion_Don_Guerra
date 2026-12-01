import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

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
        .select('id, titulo, mensaje, tipo, leida, creado_en')
        .order('creado_en', ascending: false)
        .limit(100);
    return (datos as List).cast<Map<String, dynamic>>();
  }

  Future<void> _marcarLeida(String id) async {
    await _db.from('notificaciones').update({'leida': true}).eq('id', id);
    if (!mounted) return;
    setState(() => _carga = _obtener());
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Notificaciones')),
      body: FutureBuilder<List<Map<String, dynamic>>>(
        future: _carga,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return const Center(child: Text('No se pudieron cargar las notificaciones.'));
          }
          final lista = snapshot.data ?? [];
          if (lista.isEmpty) {
            return const Center(
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                Icon(Icons.notifications_none, size: 54, color: Colors.grey),
                SizedBox(height: 12),
                Text('Todavía no tienes notificaciones.'),
              ]),
            );
          }
          return RefreshIndicator(
            onRefresh: () async => setState(() => _carga = _obtener()),
            child: ListView.separated(
              padding: const EdgeInsets.all(16),
              itemCount: lista.length,
              separatorBuilder: (_, __) => const SizedBox(height: 8),
              itemBuilder: (context, index) {
                final n = lista[index];
                final leida = n['leida'] == true;
                return Card(
                  child: ListTile(
                    leading: Icon(
                      leida ? Icons.notifications_none : Icons.notifications_active,
                      color: leida ? Colors.grey : Theme.of(context).colorScheme.primary,
                    ),
                    title: Text(n['titulo']?.toString() ?? 'Don Guerra',
                        style: TextStyle(fontWeight: leida ? FontWeight.normal : FontWeight.bold)),
                    subtitle: Text(n['mensaje']?.toString() ?? ''),
                    trailing: leida ? null : const Icon(Icons.circle, size: 9, color: Colors.blue),
                    onTap: leida ? null : () => _marcarLeida(n['id'].toString()),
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
