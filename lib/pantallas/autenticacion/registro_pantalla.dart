// Registro público: las cuentas nuevas se crean como clientes.
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../configuracion/navegacion_por_rol.dart';
import '../../configuracion/tema_app.dart';
import '../../proveedores/autenticacion_provider.dart';
import '../../proveedores/pedidos_provider.dart';

final _regexCorreo = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');

class RegistroPantalla extends StatefulWidget {
  const RegistroPantalla({super.key});

  @override
  State<RegistroPantalla> createState() => _RegistroPantallaState();
}

class _RegistroPantallaState extends State<RegistroPantalla> {
  final _form = GlobalKey<FormState>();
  final _nombre = TextEditingController();
  final _apellidos = TextEditingController();
  final _telefono = TextEditingController();
  final _correo = TextEditingController();
  final _pass = TextEditingController();
  final _pass2 = TextEditingController();
  bool _oculta = true;

  @override
  void dispose() {
    _nombre.dispose();
    _apellidos.dispose();
    _telefono.dispose();
    _correo.dispose();
    _pass.dispose();
    _pass2.dispose();
    super.dispose();
  }

  Future<void> _registrar() async {
  if (!_form.currentState!.validate()) return;
  final auth = context.read<AutenticacionProvider>();
  final error = await auth.registrar(
    nombre: _nombre.text,
    apellidos: _apellidos.text,
    correo: _correo.text,
    telefono: _telefono.text.replaceAll(RegExp(r'[\s-]'), ''),
    contrasena: _pass.text,
  );
  if (!mounted) return;
  if (error != null) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(error)));
    return;
  }
  await context.read<PedidosProvider>().cargar();
  if (!mounted) return;
  irAlDashboardSegunRol(context, auth.actual!.rol);
}

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Crear cuenta')),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Form(
          key: _form,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextFormField(
                controller: _nombre,
                textCapitalization: TextCapitalization.words,
                decoration: const InputDecoration(
                  labelText: 'Nombre(s)',
                  prefixIcon: Icon(Icons.person_outline),
                ),
                validator: (v) {
                  if (v == null || v.trim().length < 2) {
                    return 'Ingresa tu nombre';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 14),
              TextFormField(
                controller: _apellidos,
                textCapitalization: TextCapitalization.words,
                decoration: const InputDecoration(
                  labelText: 'Apellidos',
                  prefixIcon: Icon(Icons.badge_outlined),
                ),
                validator: (v) {
                  if (v == null || v.trim().length < 2) {
                    return 'Ingresa tus apellidos';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 14),
              TextFormField(
                controller: _telefono,
                keyboardType: TextInputType.phone,
                decoration: const InputDecoration(
                  labelText: 'Teléfono (10 dígitos)',
                  prefixIcon: Icon(Icons.phone_outlined),
                ),
                validator: (v) {
                  final t = (v ?? '').replaceAll(RegExp(r'[\s-]'), '');
                  if (!RegExp(r'^\d{10}$').hasMatch(t)) {
                    return 'Escribe un teléfono de 10 dígitos';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 14),
              TextFormField(
                controller: _correo,
                keyboardType: TextInputType.emailAddress,
                decoration: const InputDecoration(
                  labelText: 'Correo electrónico',
                  prefixIcon: Icon(Icons.email_outlined),
                ),
                validator: (v) {
                  if (v == null || v.trim().isEmpty) return 'Ingresa tu correo';
                  if (!_regexCorreo.hasMatch(v.trim())) return 'Correo no válido';
                  return null;
                },
              ),
              const SizedBox(height: 14),
              TextFormField(
                controller: _pass,
                obscureText: _oculta,
                decoration: InputDecoration(
                  labelText: 'Contraseña',
                  prefixIcon: const Icon(Icons.lock_outline),
                  suffixIcon: IconButton(
                    icon: Icon(
                        _oculta ? Icons.visibility : Icons.visibility_off),
                    onPressed: () => setState(() => _oculta = !_oculta),
                  ),
                ),
                validator: (v) {
                  if (v == null || v.isEmpty) return 'Crea una contraseña';
                  if (v.length < 8) return 'Mínimo 8 caracteres';
                  if (!RegExp(r'[A-Za-z]').hasMatch(v) ||
                      !RegExp(r'\d').hasMatch(v)) {
                    return 'Usa letras y números';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 14),
              TextFormField(
                controller: _pass2,
                obscureText: _oculta,
                decoration: const InputDecoration(
                  labelText: 'Confirmar contraseña',
                  prefixIcon: Icon(Icons.lock_outline),
                ),
                validator: (v) =>
                    v != _pass.text ? 'Las contraseñas no coinciden' : null,
              ),
              const SizedBox(height: 20),
              const Text(
                'La cuenta nueva se registra como cliente. El acceso de artesano y administrador lo asigna el administrador. Tu contraseña se guarda cifrada (hash), nunca en texto legible.',
                style: TextStyle(color: colorMarron, fontSize: 13),
              ),
              const SizedBox(height: 24),
              FilledButton(
                onPressed: _registrar,
                style: FilledButton.styleFrom(
                    backgroundColor: colorTerracota,
                    padding: const EdgeInsets.symmetric(vertical: 14)),
                child: const Text('Registrarme'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
