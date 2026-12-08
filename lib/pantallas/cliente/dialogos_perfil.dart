// Diálogos del perfil: editar datos propios y cambiar contraseña.
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../modelos/modelos.dart';
import '../../proveedores/autenticacion_provider.dart';

/// Edita nombre y teléfono del usuario en sesión.
class DialogoEditarPerfil extends StatefulWidget {
  final Usuario usuario;
  const DialogoEditarPerfil({super.key, required this.usuario});

  @override
  State<DialogoEditarPerfil> createState() => _DialogoEditarPerfilState();
}

class _DialogoEditarPerfilState extends State<DialogoEditarPerfil> {
  final _form = GlobalKey<FormState>();
  late final _nombre = TextEditingController(text: widget.usuario.nombre);
  late final _telefono = TextEditingController(text: widget.usuario.telefono ?? '');
  bool _guardando = false;

  @override
  void dispose() {
    _nombre.dispose();
    _telefono.dispose();
    super.dispose();
  }

  Future<void> _guardar() async {
    if (!_form.currentState!.validate()) return;
    setState(() => _guardando = true);
    final error = await context.read<AutenticacionProvider>().actualizarPerfil(
          nombre: _nombre.text,
          telefono: _telefono.text.replaceAll(RegExp(r'[\s-]'), ''),
        );
    if (!mounted) return;
    setState(() => _guardando = false);
    final messenger = ScaffoldMessenger.of(context);
    Navigator.of(context).pop();
    messenger.showSnackBar(
        SnackBar(content: Text(error ?? 'Datos actualizados')));
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Editar mis datos'),
      content: Form(
        key: _form,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextFormField(
              controller: _nombre,
              textCapitalization: TextCapitalization.words,
              decoration: const InputDecoration(labelText: 'Nombre completo'),
              validator: (v) => (v == null || v.trim().length < 3)
                  ? 'Ingresa tu nombre (mínimo 3 letras)'
                  : null,
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _telefono,
              keyboardType: TextInputType.phone,
              decoration:
                  const InputDecoration(labelText: 'Teléfono (10 dígitos)'),
              validator: (v) {
                final t = (v ?? '').replaceAll(RegExp(r'[\s-]'), '');
                return RegExp(r'^\d{10}$').hasMatch(t)
                    ? null
                    : 'Escribe un teléfono de 10 dígitos';
              },
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
            onPressed: _guardando ? null : () => Navigator.of(context).pop(),
            child: const Text('Cancelar')),
        FilledButton(
            onPressed: _guardando ? null : _guardar,
            child: const Text('Guardar')),
      ],
    );
  }
}

/// Cambia la contraseña verificando primero la actual.
class DialogoCambiarContrasena extends StatefulWidget {
  const DialogoCambiarContrasena({super.key});

  @override
  State<DialogoCambiarContrasena> createState() =>
      _DialogoCambiarContrasenaState();
}

class _DialogoCambiarContrasenaState extends State<DialogoCambiarContrasena> {
  final _form = GlobalKey<FormState>();
  final _actual = TextEditingController();
  final _nueva = TextEditingController();
  final _confirmar = TextEditingController();
  bool _guardando = false;

  @override
  void dispose() {
    _actual.dispose();
    _nueva.dispose();
    _confirmar.dispose();
    super.dispose();
  }

  Future<void> _guardar() async {
    if (!_form.currentState!.validate()) return;
    setState(() => _guardando = true);
    final error = await context
        .read<AutenticacionProvider>()
        .cambiarContrasena(actual: _actual.text, nueva: _nueva.text);
    if (!mounted) return;
    setState(() => _guardando = false);
    final messenger = ScaffoldMessenger.of(context);
    if (error == null) {
      Navigator.of(context).pop();
      messenger.showSnackBar(
          const SnackBar(content: Text('Contraseña actualizada')));
    } else {
      messenger.showSnackBar(SnackBar(content: Text(error)));
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Cambiar contraseña'),
      content: Form(
        key: _form,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextFormField(
              controller: _actual,
              obscureText: true,
              decoration: const InputDecoration(labelText: 'Contraseña actual'),
              validator: (v) =>
                  (v == null || v.isEmpty) ? 'Escribe tu contraseña actual' : null,
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _nueva,
              obscureText: true,
              decoration: const InputDecoration(labelText: 'Contraseña nueva'),
              validator: (v) {
                if (v == null || v.length < 8) return 'Mínimo 8 caracteres';
                if (!RegExp(r'[A-Za-z]').hasMatch(v) ||
                    !RegExp(r'\d').hasMatch(v)) {
                  return 'Usa letras y números';
                }
                return null;
              },
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _confirmar,
              obscureText: true,
              decoration:
                  const InputDecoration(labelText: 'Confirmar contraseña nueva'),
              validator: (v) =>
                  v != _nueva.text ? 'Las contraseñas no coinciden' : null,
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
            onPressed: _guardando ? null : () => Navigator.of(context).pop(),
            child: const Text('Cancelar')),
        FilledButton(
            onPressed: _guardando ? null : _guardar,
            child: const Text('Cambiar')),
      ],
    );
  }
}
