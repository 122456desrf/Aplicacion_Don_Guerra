
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../proveedores/autenticacion_provider.dart';

class FormularioArtesanoPantalla extends StatefulWidget {
  const FormularioArtesanoPantalla({super.key});

  @override
  State<FormularioArtesanoPantalla> createState() =>
      _FormularioArtesanoPantallaState();
}

class _FormularioArtesanoPantallaState
    extends State<FormularioArtesanoPantalla> {
  final _formKey = GlobalKey<FormState>();
  final _nombre = TextEditingController();
  final _correo = TextEditingController();
  final _contrasena = TextEditingController();

  bool _cargando = false;
  bool _mostrarContrasena = false;

  @override
  void dispose() {
    _nombre.dispose();
    _correo.dispose();
    _contrasena.dispose();
    super.dispose();
  }

  Future<void> _guardar() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _cargando = true);

    try {
      await context.read<AutenticacionProvider>().agregarArtesano(
            nombre: _nombre.text,
            correo: _correo.text,
            contrasena: _contrasena.text,
          );

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Artesano registrado correctamente')),
      );

      Navigator.pop(context);
    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('No se pudo registrar: $e')),
      );
    } finally {
      if (mounted) setState(() => _cargando = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Agregar artesano')),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Icon(Icons.handyman_outlined, size: 65),
              const SizedBox(height: 16),
              const Text(
                'Datos del artesano',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 24),
              TextFormField(
                controller: _nombre,
                decoration: const InputDecoration(
                  labelText: 'Nombre completo',
                  prefixIcon: Icon(Icons.person_outline),
                  border: OutlineInputBorder(),
                ),
                validator: (v) =>
                    v == null || v.trim().isEmpty ? 'Escribe el nombre' : null,
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _correo,
                keyboardType: TextInputType.emailAddress,
                decoration: const InputDecoration(
                  labelText: 'Correo electrónico',
                  prefixIcon: Icon(Icons.email_outlined),
                  border: OutlineInputBorder(),
                ),
                validator: (v) {
                  if (v == null || !RegExp(r'^[^@]+@[^@]+\.[^@]+$')
                      .hasMatch(v.trim())) {
                    return 'Escribe un correo válido';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _contrasena,
                obscureText: !_mostrarContrasena,
                decoration: InputDecoration(
                  labelText: 'Contraseña temporal',
                  prefixIcon: const Icon(Icons.lock_outline),
                  border: const OutlineInputBorder(),
                  suffixIcon: IconButton(
                    icon: Icon(_mostrarContrasena
                        ? Icons.visibility_off
                        : Icons.visibility),
                    onPressed: () => setState(
                      () => _mostrarContrasena = !_mostrarContrasena,
                    ),
                  ),
                ),
                validator: (v) => v == null || v.length < 8
                    ? 'Usa al menos 8 caracteres'
                    : null,
              ),
              const SizedBox(height: 24),
              FilledButton.icon(
                onPressed: _cargando ? null : _guardar,
                icon: _cargando
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.person_add),
                label: Text(
                    _cargando ? 'Registrando...' : 'Registrar artesano'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
