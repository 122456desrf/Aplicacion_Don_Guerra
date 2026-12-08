// Modelo de datos: Pedido (simple o personalizado).
import 'estado_pedido.dart';

class Pedido {
  final int id;
  final String? idUsuario;
  final int? idProducto;
  final String clienteNombre;
  final String producto;
  final int cantidad;
  double total;
  final DateTime fechaPedido;
  final String? colorDiseno;
  final String? personalizacion;
  final DateTime? fechaDeseada; // la que pide el cliente
  EstadoPedido estado;
  Cotizacion cotizacion;
  DateTime? fechaEntrega; // la estimada que fija el taller
  String? nota;

  Pedido({
    required this.id,
    required this.idUsuario,
    required this.clienteNombre,
    required this.producto,
    required this.cantidad,
    required this.total,
    required this.fechaPedido,
    this.idProducto,
    this.colorDiseno,
    this.personalizacion,
    this.fechaDeseada,
    this.estado = EstadoPedido.solicitado,
    this.cotizacion = Cotizacion.noAplica,
    this.fechaEntrega,
    this.nota,
  });

  String get codigo => '#DG-$id';
  bool get esPersonalizado => personalizacion != null;

  /// El taller aún debe poner precio a la personalización.
  bool get porCotizar =>
      esPersonalizado &&
      estado == EstadoPedido.solicitado &&
      cotizacion == Cotizacion.pendiente;

  /// El cliente debe aceptar o rechazar la cotización.
  bool get esperaRespuestaCliente =>
      esPersonalizado &&
      estado == EstadoPedido.solicitado &&
      cotizacion == Cotizacion.cotizada;

  /// El cliente solo puede cancelar mientras no se haya empezado a elaborar.
  bool get clientePuedeCancelar => estado == EstadoPedido.solicitado;
}
