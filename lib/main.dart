// Punto de entrada: registra los 3 providers y abre el splash.
import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'firebase_options.dart';
import 'servicios/notificaciones_servicio.dart';
import 'package:provider/provider.dart';
import 'configuracion/tema_app.dart';
import 'pantallas/inicio/splash_pantalla.dart';
import 'proveedores/autenticacion_provider.dart';
import 'proveedores/catalogo_provider.dart';
import 'proveedores/pedidos_provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
  await Supabase.initialize(
    url: 'https://mbhbuynbrgjfhzcjbwya.supabase.co',
    publishableKey: 'sb_publishable_hbc3ET06GN-SyadaW5NyVg_DaIGkhI2',
  );
  await NotificacionesServicio.instancia.inicializar();
  runApp(const DonGuerraApp());
}

final supabase = Supabase.instance.client;

class DonGuerraApp extends StatelessWidget {
  const DonGuerraApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => AutenticacionProvider()),
        ChangeNotifierProvider(create: (_) => CatalogoProvider()),
        ChangeNotifierProvider(create: (_) => PedidosProvider()),
      ],
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        title: 'Don Guerra',
        theme: construirTema(),
        home: const SplashPantalla(),
      ),
    );
  }
}
