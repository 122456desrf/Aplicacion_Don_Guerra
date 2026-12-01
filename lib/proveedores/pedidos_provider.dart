import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../modelos/modelos.dart';

class PedidosProvider extends ChangeNotifier {
  final _db = Supabase.instance.client;
  List<Pedido> _pedidos = [];

  Pedido _desde(Map<String, dynamic> m) => Pedido(
        id: m['id_pedido'] as int,
        idUsuario: m['id_usuario'] as String?,
        clienteNombre: (m['cliente_nombre'] ?? '') as String,
        producto: m['producto'] as String,
        cantidad: m['cantidad'] as int,
        total: (m['total'] as num).toDouble(),
        fechaPedido: DateTime.parse(m['fecha_pedido'] as String).toLocal(),
        colorDiseno: m['color_diseno'] as String?,
        personalizacion: m['personalizacion'] as String?,
        estado: EstadoPedido.values.byName(m['estado'] as String),
        fechaEntrega: m['fecha_entrega'] == null
            ? null
            : DateTime.parse(m['fecha_entrega'] as String),
      )..nota = m['nota'] as String?;

  /// Llamar después de iniciar sesión (RLS filtra según el rol).
  Future<void> cargar() async {
    try {
      final r = await _db.from('pedidos').select();
      _pedidos = (r as List).map((e) => _desde(e)).toList();
      notifyListeners();
    } catch (e) {
      debugPrint('Error cargando pedidos: $e');
    }
  }

  void limpiar() {
    _pedidos = [];
    notifyListeners();
  }

  List<Pedido> get todos {
    final l = List<Pedido>.from(_pedidos);
    l.sort((a, b) => b.fechaPedido.compareTo(a.fechaPedido));
    return l;
  }

  List<Pedido> pedidosDe(String idUsuario) =>
      todos.where((p) => p.idUsuario == idUsuario).toList();

  Pedido? porId(int id) {
    for (final p in _pedidos) {
      if (p.id == id) return p;
    }
    return null;
  }

  int contar(EstadoPedido e) => _pedidos.where((p) => p.estado == e).length;
  double get ventasTotales => _pedidos.fold<double>(0, (s, p) => s + p.total);

  Future<Pedido> crear({
    required Usuario cliente,
    required String producto,
    required int cantidad,
    required double total,
    String? colorDiseno,
    String? personalizacion,
    DateTime? fechaDeseada,
  }) async {
    final m = await _db.from('pedidos').insert({
      'id_usuario': cliente.id,
      'cliente_nombre': cliente.nombre,
      'producto': producto,
      'cantidad': cantidad,
      'total': total,
      'color_diseno': colorDiseno,
      'personalizacion': personalizacion,
      'fecha_entrega': fechaDeseada?.toIso8601String().substring(0, 10),
    }).select().single();
    final p = _desde(m);
    _pedidos.add(p);
    notifyListeners();
    return p;
  }

  /// Crea el pedido y descuenta existencias en una sola transacción SQL.
  /// Evita que exista un pedido si el stock no pudo reservarse.
  Future<Pedido> crearDesdeCatalogo({
    required Usuario cliente,
    required int idProducto,
    required int cantidad,
  }) async {
    if (cantidad <= 0) throw ArgumentError('La cantidad debe ser mayor que cero');
    final respuesta = await _db.rpc('dg_crear_pedido_catalogo', params: {
      'p_id_producto': idProducto,
      'p_cantidad': cantidad,
      'p_cliente_nombre': cliente.nombre,
    });
    final m = Map<String, dynamic>.from(respuesta as Map);
    final pedido = _desde(m);
    _pedidos.add(pedido);
    notifyListeners();
    return pedido;
  }

  Future<void> actualizar(int id,
      {required EstadoPedido estado,
      DateTime? fechaEntrega,
      String? nota,
      double? total}) async {
    final notaLimpia = (nota == null || nota.trim().isEmpty) ? null : nota.trim();
    final datos = <String, dynamic>{
      'estado': estado.name,
      'fecha_entrega': fechaEntrega?.toIso8601String().substring(0, 10),
      'nota': notaLimpia,
      if (total != null) 'total': total,
    };
    await _db.from('pedidos').update(datos).eq('id_pedido', id);
    final p = porId(id);
    if (p != null) {
      p.estado = estado;
      p.fechaEntrega = fechaEntrega;
      if (total != null) p.total = total;
      p.nota = notaLimpia;
    }
    notifyListeners();
  }
}