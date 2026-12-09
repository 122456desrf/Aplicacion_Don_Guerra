// Estados de un pedido y estados de la cotización (pedidos personalizados).

enum EstadoPedido { solicitado, enElaboracion, terminado, entregado, cancelado }

/// Etapas del flujo normal (sin "cancelado"): línea de tiempo y resúmenes.
const flujoPedido = [
  EstadoPedido.solicitado,
  EstadoPedido.enElaboracion,
  EstadoPedido.terminado,
  EstadoPedido.entregado,
];

extension EstadoPedidoX on EstadoPedido {
  String get etiqueta => switch (this) {
        EstadoPedido.solicitado => 'Solicitud recibida',
        EstadoPedido.enElaboracion => 'En proceso de elaboración',
        EstadoPedido.terminado => 'Terminado',
        EstadoPedido.entregado => 'Entregado',
        EstadoPedido.cancelado => 'Cancelado',
      };

  /// Transiciones válidas (el servidor las vuelve a validar con un trigger).
  List<EstadoPedido> get siguientes => switch (this) {
        EstadoPedido.solicitado => [
            EstadoPedido.enElaboracion,
            EstadoPedido.cancelado
          ],
        EstadoPedido.enElaboracion => [
            EstadoPedido.terminado,
            EstadoPedido.cancelado
          ],
        EstadoPedido.terminado => [EstadoPedido.entregado],
        EstadoPedido.entregado => [],
        EstadoPedido.cancelado => [],
      };

  /// Un pedido final ya no cambia de estado.
  bool get esFinal =>
      this == EstadoPedido.entregado || this == EstadoPedido.cancelado;
}

/// Proceso de aprobación de precio de un pedido personalizado.
enum Cotizacion { noAplica, pendiente, cotizada, aceptada, rechazada }

extension CotizacionX on Cotizacion {
  String get valorBd => switch (this) {
        Cotizacion.noAplica => 'no_aplica',
        Cotizacion.pendiente => 'pendiente',
        Cotizacion.cotizada => 'cotizada',
        Cotizacion.aceptada => 'aceptada',
        Cotizacion.rechazada => 'rechazada',
      };

  String get etiqueta => switch (this) {
        Cotizacion.noAplica => '',
        Cotizacion.pendiente => 'Pendiente de cotizar',
        Cotizacion.cotizada => 'Cotización enviada',
        Cotizacion.aceptada => 'Cotización aceptada',
        Cotizacion.rechazada => 'Cotización rechazada',
      };

  static Cotizacion desdeBd(Object? valor) => switch (valor?.toString()) {
        'pendiente' => Cotizacion.pendiente,
        'cotizada' => Cotizacion.cotizada,
        'aceptada' => Cotizacion.aceptada,
        'rechazada' => Cotizacion.rechazada,
        _ => Cotizacion.noAplica,
      };
}
