// Seguimiento de un pedido: estado, cotización y cancelación (vista del cliente).
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../configuracion/tema_app.dart';
import '../../modelos/modelos.dart';
import '../../proveedores/catalogo_provider.dart';
import '../../proveedores/pedidos_provider.dart';
import '../../utilidades/formato.dart';
import '../../widgets_compartidos/estado_vacio.dart';
import '../../widgets_compartidos/etiqueta_estado_pedido.dart';
import '../../widgets_compartidos/linea_tiempo_pedido.dart';

/// Seguimiento del pedido (vista del cliente).
class SeguimientoPedidoPantalla extends StatelessWidget {
  final int pedidoId;
  const SeguimientoPedidoPantalla({super.key, required this.pedidoId});

  Future<bool> _confirmar(BuildContext context, String titulo, String texto,
      String accion) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(titulo),
        content: Text(texto),
        actions: [
          TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: const Text('Volver')),
          FilledButton(
              onPressed: () => Navigator.of(ctx).pop(true),
              child: Text(accion)),
        ],
      ),
    );
    return ok == true;
  }

  Future<void> _cancelar(BuildContext context, Pedido p) async {
    final pedidos = context.read<PedidosProvider>();
    final catalogo = context.read<CatalogoProvider>();
    final messenger = ScaffoldMessenger.of(context);
    final ok = await _confirmar(context, 'Cancelar pedido',
        '¿Seguro que quieres cancelar el pedido ${p.codigo}? Solo se puede cancelar antes de que empiece la elaboración.',
        'Cancelar pedido');
    if (!ok) return;
    try {
      await pedidos.cancelar(p.id);
      await catalogo.cargar();
      messenger.showSnackBar(const SnackBar(content: Text('Pedido cancelado')));
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text('No se pudo cancelar: $e')));
    }
  }

  Future<void> _responder(BuildContext context, Pedido p,
      {required bool acepta}) async {
    final pedidos = context.read<PedidosProvider>();
    final messenger = ScaffoldMessenger.of(context);
    final ok = await _confirmar(
        context,
        acepta ? 'Aceptar cotización' : 'Rechazar cotización',
        acepta
            ? 'Aceptas el precio de ${totalTexto(p)} para esta personalización. El taller comenzará a elaborarla.'
            : 'Si rechazas la cotización, el pedido se cancelará.',
        acepta ? 'Aceptar' : 'Rechazar');
    if (!ok) return;
    try {
      await pedidos.responderCotizacion(p.id, acepta: acepta);
      messenger.showSnackBar(SnackBar(
          content: Text(acepta ? 'Cotización aceptada' : 'Cotización rechazada')));
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text('No se pudo responder: $e')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.watch<PedidosProvider>().porId(pedidoId);
    if (p == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Seguimiento de pedido')),
        body: const EstadoVacio(
            icono: Icons.search_off,
            titulo: 'Pedido no encontrado',
            mensaje: 'Este pedido ya no existe.'),
      );
    }
    return Scaffold(
      appBar: AppBar(title: Text('Pedido ${p.codigo}')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(p.producto,
              style: const TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.bold,
                  color: colorMarronOscuro)),
          const SizedBox(height: 6),
          Align(
              alignment: Alignment.centerLeft,
              child: EtiquetaEstadoPedido(estado: p.estado)),
          const SizedBox(height: 12),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Cantidad: ${p.cantidad} pza'),
                  Text('Total: ${totalTexto(p)}'),
                  Text('Pedido el ${fechaCorta(p.fechaPedido)}'),
                  if (p.fechaDeseada != null)
                    Text('Fecha deseada: ${fechaCorta(p.fechaDeseada!)}'),
                  if (p.fechaEntrega != null)
                    Text('Entrega estimada: ${fechaCorta(p.fechaEntrega!)}'),
                  if (p.colorDiseno != null) Text('Color: ${p.colorDiseno}'),
                  if (p.personalizacion != null)
                    Text('Personalización: ${p.personalizacion}'),
                  if (p.esPersonalizado)
                    Text('Cotización: ${p.cotizacion.etiqueta}',
                        style: const TextStyle(fontWeight: FontWeight.w700)),
                  if (p.nota != null) ...[
                    const Divider(),
                    Text('Nota del artesano: ${p.nota}'),
                  ],
                ],
              ),
            ),
          ),
          if (p.esperaRespuestaCliente) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: colorOcre.withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(16),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                      'El taller cotizó tu pieza en ${totalTexto(p)}. ¿La aceptas?',
                      style: const TextStyle(
                          fontWeight: FontWeight.w800,
                          color: colorMarronOscuro)),
                  const SizedBox(height: 10),
                  FilledButton.icon(
                    onPressed: () => _responder(context, p, acepta: true),
                    icon: const Icon(Icons.check),
                    label: const Text('Aceptar cotización'),
                  ),
                  const SizedBox(height: 8),
                  OutlinedButton.icon(
                    onPressed: () => _responder(context, p, acepta: false),
                    icon: const Icon(Icons.close),
                    label: const Text('Rechazar cotización'),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 22),
          const Text('Estado del trabajo artesanal',
              style: TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w900,
                  color: colorMarronOscuro)),
          const SizedBox(height: 14),
          LineaTiempoPedido(estado: p.estado),
          if (p.clientePuedeCancelar) ...[
            const SizedBox(height: 22),
            OutlinedButton.icon(
              onPressed: () => _cancelar(context, p),
              icon: const Icon(Icons.cancel_outlined),
              label: const Text('Cancelar pedido'),
            ),
          ],
        ],
      ),
    );
  }
}
