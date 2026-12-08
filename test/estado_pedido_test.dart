import 'package:flutter_test/flutter_test.dart';
import 'package:don_guerra_app/modelos/modelos.dart';

void main() {
  test('solo se permiten las transiciones de estado definidas', () {
    expect(EstadoPedido.solicitado.siguientes,
        [EstadoPedido.enElaboracion, EstadoPedido.cancelado]);
    expect(EstadoPedido.terminado.siguientes, [EstadoPedido.entregado]);
    expect(EstadoPedido.entregado.siguientes, isEmpty);
    expect(EstadoPedido.cancelado.esFinal, isTrue);
  });

  test('un personalizado nuevo está por cotizar y luego espera al cliente', () {
    final p = Pedido(
      id: 1,
      idUsuario: 'u1',
      clienteNombre: 'Cliente',
      producto: 'Alcancía (Figuras)',
      cantidad: 10,
      total: 0,
      fechaPedido: DateTime(2026, 11, 24),
      personalizacion: 'Alcancías de delfines de 20 cm',
      cotizacion: Cotizacion.pendiente,
    );
    expect(p.porCotizar, isTrue);
    expect(p.esperaRespuestaCliente, isFalse);

    p.cotizacion = Cotizacion.cotizada;
    p.total = 2500;
    expect(p.porCotizar, isFalse);
    expect(p.esperaRespuestaCliente, isTrue);
  });

  test('la cotización se lee de la base de datos con valor por defecto', () {
    expect(CotizacionX.desdeBd('aceptada'), Cotizacion.aceptada);
    expect(CotizacionX.desdeBd(null), Cotizacion.noAplica);
    expect(Cotizacion.rechazada.valorBd, 'rechazada');
  });
}
