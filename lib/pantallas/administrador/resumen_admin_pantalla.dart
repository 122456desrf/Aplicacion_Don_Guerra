// Resumen del negocio: productos, usuarios, pedidos y ventas.
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../configuracion/tema_app.dart';
import '../../modelos/modelos.dart';
import '../../proveedores/autenticacion_provider.dart';
import '../../proveedores/catalogo_provider.dart';
import '../../proveedores/pedidos_provider.dart';
import '../../utilidades/formato.dart';
import '../../widgets_compartidos/animaciones.dart';
import '../../widgets_compartidos/boton_cerrar_sesion.dart';
import '../../widgets_compartidos/campana_notificaciones.dart';
import '../../widgets_compartidos/cabecera_degradada.dart';
import '../../widgets_compartidos/tarjeta_estadistica.dart';

class ResumenAdminPantalla extends StatelessWidget {
  const ResumenAdminPantalla({super.key});

  @override
  Widget build(BuildContext context) {
    final usuario = context.watch<AutenticacionProvider>().actual!;
    final usuarios = context.watch<AutenticacionProvider>().usuarios;
    final productos = context.watch<CatalogoProvider>().productos;
    final orders = context.watch<PedidosProvider>();
    final agotadosLista =
        productos.where((p) => p.activo && !p.disponible).toList();
    final agotados = agotadosLista.length;
    final proximos = orders.proximosAEntrega;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Panel de administración'),
        actions: const [CampanaNotificaciones(), BotonCerrarSesion()],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Aparicion(
            child: CabeceraDegradada(
              saludo: 'Hola, ${usuario.nombre.split(' ').first}',
              subtitulo: 'Resumen del negocio',
              emoji: '📊',
              gradiente: degradadoTierra,
            ),
          ),
          const SizedBox(height: 16),
          GridView.count(
            crossAxisCount: 2,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            crossAxisSpacing: 12,
            mainAxisSpacing: 12,
            childAspectRatio: 1.3,
            children: [
              Aparicion(
                retraso: Aparicion.escalon(1),
                child: TarjetaEstadistica(
                    icono: Icons.storefront,
                    valor: '${productos.length}',
                    etiqueta: 'Productos',
                    color: colorTalavera),
              ),
              Aparicion(
                retraso: Aparicion.escalon(2),
                child: TarjetaEstadistica(
                    icono: Icons.warning_amber_outlined,
                    valor: '$agotados',
                    etiqueta: 'Agotados',
                    color: colorRosaMexicano),
              ),
              Aparicion(
                retraso: Aparicion.escalon(3),
                child: TarjetaEstadistica(
                    icono: Icons.people_outline,
                    valor: '${usuarios.length}',
                    etiqueta: 'Usuarios',
                    color: colorTurquesa),
              ),
              Aparicion(
                retraso: Aparicion.escalon(4),
                child: TarjetaEstadistica(
                    icono: Icons.inventory_2_outlined,
                    valor: '${orders.todos.length}',
                    etiqueta: 'Pedidos',
                    color: colorOcre),
              ),
            ],
          ),
          const SizedBox(height: 12),
          SizedBox(
            height: 120,
            child: Aparicion(
              retraso: Aparicion.escalon(5),
              child: TarjetaEstadistica(
                  icono: Icons.attach_money,
                  valor: dinero(orders.ventasTotales),
                  etiqueta: 'Ventas (pedidos terminados y entregados)',
                  color: colorHoja),
            ),
          ),
          const SizedBox(height: 20),
          const Text('Requiere atención',
              style: TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w900,
                  color: colorMarronOscuro)),
          const SizedBox(height: 10),
          _FilaAviso(
            icono: Icons.mark_email_unread_outlined,
            color: colorTalavera,
            titulo: 'Pedidos nuevos',
            detalle: '${orders.contar(EstadoPedido.solicitado)} por atender',
          ),
          _FilaAviso(
            icono: Icons.request_quote_outlined,
            color: colorOcre,
            titulo: 'Personalizados por cotizar',
            detalle: '${orders.porCotizar} esperando precio',
          ),
          _FilaAviso(
            icono: Icons.local_shipping_outlined,
            color: colorTurquesa,
            titulo: 'Entregas próximas (7 días)',
            detalle: proximos.isEmpty
                ? 'Sin entregas próximas'
                : proximos
                    .take(3)
                    .map((p) => '${p.codigo} · ${fechaCorta(p.fechaEntrega!)}')
                    .join('\n'),
          ),
          _FilaAviso(
            icono: Icons.warning_amber_outlined,
            color: colorRosaMexicano,
            titulo: 'Productos no disponibles',
            detalle: agotadosLista.isEmpty
                ? 'Todo el catálogo tiene existencias'
                : agotadosLista.take(4).map((p) => p.nombre).join('\n'),
          ),
        ],
      ),
    );
  }
}

class _FilaAviso extends StatelessWidget {
  final IconData icono;
  final Color color;
  final String titulo;
  final String detalle;
  const _FilaAviso({
    required this.icono,
    required this.color,
    required this.titulo,
    required this.detalle,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: colorMarronOscuro.withValues(alpha: 0.07),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          CircleAvatar(
            radius: 20,
            backgroundColor: color.withValues(alpha: 0.16),
            child: Icon(icono, color: color, size: 20),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(titulo,
                    style: const TextStyle(
                        fontWeight: FontWeight.w800,
                        color: colorMarronOscuro)),
                const SizedBox(height: 2),
                Text(detalle, style: const TextStyle(color: colorMarron)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
