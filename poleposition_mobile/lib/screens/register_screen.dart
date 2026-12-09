import 'package:flutter/material.dart';

import '../core/api_client.dart';
import '../services/api.dart';

class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key});

  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  final _formKey = GlobalKey<FormState>();
  final _first = TextEditingController();
  final _last = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _confirm = TextEditingController();
  bool _loading = false;
  String? _error;

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      await Api.register(_first.text.trim(), _last.text.trim(),
          _email.text.trim(), _password.text);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Registracija uspješna. Prijavite se.')));
      Navigator.of(context).pop();
    } on ApiException catch (e) {
      setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Widget _field(TextEditingController c, String label,
      {bool obscure = false,
      TextInputType? type,
      String? Function(String?)? validator}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: TextFormField(
        controller: c,
        obscureText: obscure,
        keyboardType: type,
        decoration:
            InputDecoration(labelText: label, border: const OutlineInputBorder()),
        validator: validator ??
            (v) => (v == null || v.trim().isEmpty) ? '$label je obavezno polje.' : null,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Registracija')),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Form(
          key: _formKey,
          child: Column(
            children: [
              _field(_first, 'Ime'),
              _field(_last, 'Prezime'),
              _field(_email, 'Email',
                  type: TextInputType.emailAddress,
                  validator: (v) {
                    if (v == null || v.trim().isEmpty) return 'Email je obavezan.';
                    if (!v.contains('@')) return 'Unesite ispravan email.';
                    return null;
                  }),
              _field(_password, 'Lozinka', obscure: true, validator: (v) {
                if (v == null || v.isEmpty) return 'Lozinka je obavezna.';
                if (v.length < 8) return 'Lozinka mora imati najmanje 8 znakova.';
                return null;
              }),
              _field(_confirm, 'Potvrda lozinke', obscure: true, validator: (v) =>
                  v != _password.text ? 'Lozinke se ne podudaraju.' : null),
              if (_error != null)
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Text(_error!, style: const TextStyle(color: Colors.red)),
                ),
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  onPressed: _loading ? null : _submit,
                  child: _loading
                      ? const SizedBox(
                          height: 20,
                          width: 20,
                          child: CircularProgressIndicator(strokeWidth: 2))
                      : const Text('Registruj se'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}