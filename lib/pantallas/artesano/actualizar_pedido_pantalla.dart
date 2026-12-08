// FORMULARIO del taller/administración: revisar, cotizar y actualizar pedidos.
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../configuracion/tema_app.dart';
import '../../modelos/modelos.dart';
import '../../proveedores/catalogo_provider.dart';
import '../../proveedores/pedidos_provider.dart';
import '../../utilidades/formato.dart';
import '../../widgets_compartidos/estado_vacio.dart';

/// FORMULARIO DEL DOMINIO (artesano / administrador): actualiza estado,
/// cotización, precio y entrega. Para un pedido personalizado el flujo es:
/// pendiente → (taller cotiza) cotizada → (cliente responde) aceptada/rechazada.
class ActualizarPedidoPantalla extends StatefulWidget {
  final int pedidoId;
  const ActualizarPedidoPantalla({super.key, required this.pedidoId});

  @override
  State<ActualizarPedidoPantalla> createState() => _ActualizarPedidoPantallaState();
}

class _ActualizarPedidoPantallaState extends State<ActualizarPedidoPantalla> {
  final _form = GlobalKey<FormState>();
  late final TextEditingController _nota;
  late final TextEditingController _precio;
  late EstadoPedido _estado;
  DateTime? _entrega;
  bool _guardando = false;

  @override
  void initState() {
    super.initState();
    final p = context.read<PedidosProvider>().porId(widget.pedidoId)!;
    _estado = p.estado;
    _entrega = p.fechaEntrega ?? p.fechaDeseada;
    _nota = TextEditingController(text: p.nota ?? '');
    _precio = TextEditingController(
        text: p.total == 0 ? '' : p.total.toStringAsFixed(0));
  }

  @override
  void dispose() {
    _nota.dispose();
    _precio.dispose();
    super.dispose();
  }

  Future<void> _elegirFecha() async {
    final hoy = DateTime.now();
    final f = await showDatePicker(
      context: context,
      initialDate: _entrega ?? hoy.add(const Duration(days: 7)),
      firstDate: hoy.subtract(const Duration(days: 30)),
      lastDate: hoy.add(const Duration(days: 365)),
    );
    if (f != null) setState(() => _entrega = f);
  }

  Future<void> _guardar(
    Pedido p, {
    EstadoPedido? estado,
    Cotizacion? cotizacion,
  }) async {
    if (_guardando || !_form.currentState!.validate()) return;
    final pedidos = context.read<PedidosProvider>();
    final catalogo = context.read<CatalogoProvider>();
    final messenger = ScaffoldMessenger.of(context);
    final nav = Navigator.of(context);
    setState(() => _guardando = true);
    try {
      await pedidos.actualizar(
        widget.pedidoId,
        estado: estado ?? _estado,
        cotizacion: cotizacion,
        fechaEntrega: _entrega,
        nota: _nota.text,
        total: double.tryParse(_precio.text.trim()),
      );
      // Si se canceló, el servidor devolvió existencias al inventario.
      if ((estado ?? _estado) == EstadoPedido.cancelado) await catalogo.cargar();
      messenger.showSnackBar(const SnackBar(content: Text('Pedido actualizado')));
      nav.pop();
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text('No se pudo guardar: $e')));
    } finally {
      if (mounted) setState(() => _guardando = false);
    }
  }

  Future<void> _enviarCotizacion(Pedido p) async {
    final precio = double.tryParse(_precio.text.trim());
    if (precio == null || precio <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('Escribe el precio total de la cotización')));
      return;
    }
    await _guardar(p, estado: EstadoPedido.solicitado, cotizacion: Cotizacion.cotizada);
  }

  Future<void> _rechazarSolicitud(Pedido p) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Rechazar solicitud'),
        content: const Text(
            'El pedido se cancelará y el cliente recibirá tu nota. ¿Continuar?'),
        actions: [
          TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: const Text('Volver')),
          FilledButton(
              onPressed: () => Navigator.of(ctx).pop(true),
              child: const Text('Rechazar')),
        ],
      ),
    );
    if (ok == true) {
      await _guardar(p,
          estado: EstadoPedido.cancelado, cotizacion: Cotizacion.rechazada);
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.watch<PedidosProvider>().porId(widget.pedidoId);
    if (p == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Pedido')),
        body: const EstadoVacio(
            icono: Icons.search_off,
            titulo: 'Pedido no encontrado',
            mensaje: 'Este pedido ya no existe.'),
      );
    }

    // Solo se ofrecen estados válidos desde el actual. Un personalizado no
    // puede empezar a elaborarse hasta que el cliente acepte la cotización.
    final opciones = <EstadoPedido>[
      p.estado,
      for (final e in p.estado.siguientes)
        if (!(e == EstadoPedido.enElaboracion &&
            p.esPersonalizado &&
            p.cotizacion != Cotizacion.aceptada))
          e,
    ];
    final enCotizacion = p.esPersonalizado &&
        p.estado == EstadoPedido.solicitado &&
        (p.cotizacion == Cotizacion.pendiente ||
            p.cotizacion == Cotizacion.cotizada);

    return Scaffold(
      appBar: AppBar(title: Text('Pedido ${p.codigo}')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            color: Colors.white,
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(p.producto,
                      style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                          color: colorMarronOscuro)),
                  const SizedBox(height: 4),
                  Text('Cliente: ${p.clienteNombre}'),
                  Text('Cantidad: ${p.cantidad} pza · ${totalTexto(p)}'),
                  Text('Pedido el ${fechaCorta(p.fechaPedido)}'),
                  if (p.fechaDeseada != null)
                    Text('Fecha deseada por el cliente: ${fechaCorta(p.fechaDeseada!)}'),
                  if (p.colorDiseno != null) Text('Color: ${p.colorDiseno}'),
                  if (p.personalizacion != null)
                    Text('Personalización: ${p.personalizacion}'),
                  if (p.esPersonalizado)
                    Text('Cotización: ${p.cotizacion.etiqueta}',
                        style: const TextStyle(fontWeight: FontWeight.w700)),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          Text(enCotizacion ? 'Revisión y cotización' : 'Actualizar pedido',
              style: const TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 16,
                  color: colorMarronOscuro)),
          if (p.cotizacion == Cotizacion.cotizada && enCotizacion)
            const Padding(
              padding: EdgeInsets.only(top: 6),
              child: Text(
                  'Cotización enviada: esperando la respuesta del cliente. Puedes corregirla y reenviarla.',
                  style: TextStyle(color: colorMarron)),
            ),
          const SizedBox(height: 10),
          Form(
            key: _form,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (!enCotizacion) ...[
                  DropdownButtonFormField<EstadoPedido>(
                    initialValue: _estado,
                    decoration: const InputDecoration(labelText: 'Estado'),
                    items: [
                      for (final e in opciones)
                        DropdownMenuItem(value: e, child: Text(e.etiqueta)),
                    ],
                    onChanged: p.estado.esFinal
                        ? null
                        : (v) => setState(() => _estado = v ?? _estado),
                  ),
                  const SizedBox(height: 14),
                ],
                TextFormField(
                  controller: _precio,
                  keyboardType: TextInputType.number,
                  decoration: InputDecoration(
                      labelText: 'Precio total (MXN)',
                      helperText: enCotizacion
                          ? 'Obligatorio para enviar la cotización'
                          : 'Déjalo vacío si aún no lo cotizas'),
                  validator: (v) {
                    if (v == null || v.trim().isEmpty) return null;
                    final n = double.tryParse(v.trim());
                    if (n == null || n < 0) return 'Ingresa un número válido';
                    return null;
                  },
                ),
                const SizedBox(height: 14),
                OutlinedButton.icon(
                  onPressed: _elegirFecha,
                  icon: const Icon(Icons.calendar_today),
                  label: Text(_entrega == null
                      ? 'Fecha estimada de entrega'
                      : 'Entrega estimada: ${fechaCorta(_entrega!)}'),
                ),
                const SizedBox(height: 14),
                TextFormField(
                  controller: _nota,
                  maxLines: 3,
                  maxLength: 200,
                  decoration: InputDecoration(
                      labelText: enCotizacion
                          ? 'Comentario para el cliente'
                          : 'Nota para el cliente (opcional)',
                      alignLabelWithHint: true),
                ),
                const SizedBox(height: 10),
                if (enCotizacion) ...[
                  FilledButton.icon(
                    onPressed: _guardando ? null : () => _enviarCotizacion(p),
                    icon: const Icon(Icons.send_outlined),
                    label: Text(p.cotizacion == Cotizacion.cotizada
                        ? 'Reenviar cotización'
                        : 'Enviar cotización'),
                    style: FilledButton.styleFrom(
                        backgroundColor: colorTerracota,
                        padding: const EdgeInsets.symmetric(vertical: 14)),
                  ),
                  const SizedBox(height: 10),
                  OutlinedButton.icon(
                    onPressed: _guardando ? null : () => _rechazarSolicitud(p),
                    icon: const Icon(Icons.block),
                    label: const Text('Rechazar solicitud'),
                  ),
                ] else if (!p.estado.esFinal)
                  FilledButton(
                    onPressed: _guardando ? null : () => _guardar(p),
                    style: FilledButton.styleFrom(
                        backgroundColor: colorTerracota,
                        padding: const EdgeInsets.symmetric(vertical: 14)),
                    child: const Text('Guardar cambios'),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
