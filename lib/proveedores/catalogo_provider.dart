import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../modelos/modelos.dart';

class CatalogoProvider extends ChangeNotifier {
  CatalogoProvider() {
    cargar();
  }

  static const categorias = [
    'Macetas', 'Jarrones', 'Tazas', 'Decoración', 'Figuras', 'Personalizados',
  ];

  final _db = Supabase.instance.client;
  List<Producto> _productos = [];
  bool _cargando = false;
  String? _error;
  bool get cargando => _cargando;
  String? get error => _error;
  List<Producto> get productos => List.unmodifiable(_productos);

  Producto _desde(Map<String, dynamic> m) => Producto(
        id: m['id_producto'] as int,
        nombre: m['nombre'] as String,
        categoria: m['categoria'] as String,
        descripcion: (m['descripcion'] ?? '') as String,
        precio: (m['precio'] as num).toDouble(),
        material: (m['material'] ?? '') as String,
        stock: (m['stock'] as num).toInt(),
        emoji: (m['emoji'] ?? '') as String,
        activo: (m['activo'] as bool?) ?? true,
      );

  Future<void> cargar() async {
    _cargando = true;
    _error = null;
    notifyListeners();
    try {
      final r = await _db.from('productos').select().order('id_producto');
      _productos = (r as List).map((e) => _desde(Map<String, dynamic>.from(e))).toList();
    } catch (e, st) {
      _error = e.toString();
      debugPrint('Error cargando catálogo: $e');
      debugPrint('$st');
    } finally {
      _cargando = false;
      notifyListeners();
    }
  }

  Future<void> agregar({
    required String nombre,
    required String categoria,
    required String descripcion,
    required double precio,
    required String material,
    required int stock,
    required String emoji,
  }) async {
    await _db.from('productos').insert({
      'nombre': nombre, 'categoria': categoria, 'descripcion': descripcion,
      'precio': precio, 'material': material, 'stock': stock, 'emoji': emoji,
    });
    await cargar();
  }

  Future<void> actualizar(Producto n) async {
    await _db.from('productos').update({
      'nombre': n.nombre, 'categoria': n.categoria, 'descripcion': n.descripcion,
      'precio': n.precio, 'material': n.material, 'stock': n.stock, 'emoji': n.emoji,
    }).eq('id_producto', n.id);
    await cargar();
  }

  /// Baja lógica: el producto se oculta del catálogo pero se conserva para el
  /// historial de pedidos. Con [activo] = true se vuelve a publicar.
  Future<void> cambiarActivo(int id, {required bool activo}) async {
    await _db.from('productos').update({'activo': activo}).eq('id_producto', id);
    await cargar();
  }

  Future<void> descontarStock(int id, int cantidad) async {
    if (cantidad <= 0) {
      throw ArgumentError.value(cantidad, 'cantidad', 'Debe ser mayor que cero');
    }
    await _db.rpc('descontar_stock',
        params: {'p_id': id, 'p_cantidad': cantidad});
    await cargar();
  }
}