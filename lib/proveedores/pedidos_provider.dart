import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../modelos/modelos.dart';

class PedidosProvider extends ChangeNotifier {
  final _db = Supabase.instance.client;
  List<Pedido> _pedidos = [];

  static DateTime? _fecha(Object? v) =>
      v == null ? null : DateTime.parse(v as String);

  Pedido _desde(Map<String, dynamic> m) => Pedido(
        id: m['id_pedido'] as int,
        idUsuario: m['id_usuario'] as String?,
        idProducto: (m['id_producto'] as num?)?.toInt(),
        clienteNombre: (m['cliente_nombre'] ?? '') as String,
        producto: m['producto'] as String,
        cantidad: m['cantidad'] as int,
        total: (m['total'] as num).toDouble(),
        fechaPedido: DateTime.parse(m['fecha_pedido'] as String).toLocal(),
        colorDiseno: m['color_diseno'] as String?,
        personalizacion: m['personalizacion'] as String?,
        fechaDeseada: _fecha(m['fecha_deseada']),
        estado: EstadoPedido.values.byName(m['estado'] as String),
        cotizacion: CotizacionX.desdeBd(m['cotizacion']),
        fechaEntrega: _fecha(m['fecha_entrega']),
      )..nota = m['nota'] as String?;

  /// Llamar después de iniciar sesión (RLS filtra según el rol).
  Future<void> cargar() async {
    try {
      final r = await _db.from('pedidos').select();
      _pedidos = (r as List)
          .map((e) => _desde(Map<String, dynamic>.from(e)))
          .toList();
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

  /// Ventas del periodo = suma de los pedidos TERMINADOS o ENTREGADOS.
  /// No cuentan los cancelados, los que siguen por cotizar ni los que aún
  /// están en proceso, porque todavía no son un ingreso asegurado.
  double get ventasTotales => _pedidos
      .where((p) =>
          p.estado == EstadoPedido.terminado ||
          p.estado == EstadoPedido.entregado)
      .fold<double>(0, (s, p) => s + p.total);

  /// Personalizados esperando que el taller ponga precio.
  int get porCotizar => _pedidos.where((p) => p.porCotizar).length;

  /// Pedidos activos con entrega estimada en los próximos 7 días (o vencida).
  List<Pedido> get proximosAEntrega {
    final limite = DateTime.now().add(const Duration(days: 7));
    final l = _pedidos
        .where((p) =>
            !p.estado.esFinal &&
            p.fechaEntrega != null &&
            !p.fechaEntrega!.isAfter(limite))
        .toList();
    l.sort((a, b) => a.fechaEntrega!.compareTo(b.fechaEntrega!));
    return l;
  }

  static String _dia(DateTime d) => d.toIso8601String().substring(0, 10);

  /// Crea un pedido personalizado. El servidor fuerza estado "solicitado",
  /// total 0 y cotización "pendiente": el cliente no puede fijar el precio.
  Future<Pedido> crearPersonalizado({
    required Usuario cliente,
    required String producto,
    required int cantidad,
    required String colorDiseno,
    required String personalizacion,
    required DateTime fechaDeseada,
  }) async {
    final respuesta = await _db.rpc('dg_crear_pedido_personalizado', params: {
      'p_producto': producto,
      'p_cantidad': cantidad,
      'p_color': colorDiseno,
      'p_descripcion': personalizacion,
      'p_fecha': _dia(fechaDeseada),
      'p_cliente_nombre': cliente.nombre,
    });
    final pedido = _desde(Map<String, dynamic>.from(respuesta as Map));
    _pedidos.add(pedido);
    notifyListeners();
    return pedido;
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

  /// El cliente cancela su pedido (solo si sigue en "solicitado").
  /// El servidor devuelve las existencias al inventario.
  Future<void> cancelar(int id) async {
    await _db.rpc('dg_cancelar_pedido', params: {'p_id': id});
    await cargar();
  }

  /// El cliente acepta o rechaza la cotización de un pedido personalizado.
  Future<void> responderCotizacion(int id, {required bool acepta}) async {
    await _db.rpc('dg_responder_cotizacion',
        params: {'p_id': id, 'p_acepta': acepta});
    await cargar();
  }

  /// Taller/administración: cambia estado, cotización, precio, entrega y nota.
  /// El servidor rechaza las transiciones de estado no permitidas.
  Future<void> actualizar(int id,
      {required EstadoPedido estado,
      Cotizacion? cotizacion,
      DateTime? fechaEntrega,
      String? nota,
      double? total}) async {
    final notaLimpia = (nota == null || nota.trim().isEmpty) ? null : nota.trim();
    final datos = <String, dynamic>{
      'estado': estado.name,
      'fecha_entrega': fechaEntrega == null ? null : _dia(fechaEntrega),
      'nota': notaLimpia,
      if (total != null) 'total': total,
      if (cotizacion != null) 'cotizacion': cotizacion.valorBd,
    };
    await _db.from('pedidos').update(datos).eq('id_pedido', id);
    final p = porId(id);
    if (p != null) {
      p.estado = estado;
      p.fechaEntrega = fechaEntrega;
      if (total != null) p.total = total;
      if (cotizacion != null) p.cotizacion = cotizacion;
      p.nota = notaLimpia;
    }
    notifyListeners();
  }
}
