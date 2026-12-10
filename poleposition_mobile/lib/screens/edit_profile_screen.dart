import 'package:flutter/material.dart';

import '../core/api_client.dart';
import '../services/api.dart';

class EditProfileScreen extends StatefulWidget {
  const EditProfileScreen({super.key});

  @override
  State<EditProfileScreen> createState() => _EditProfileScreenState();
}

class _EditProfileScreenState extends State<EditProfileScreen> {
  final _profileKey = GlobalKey<FormState>();
  final _passwordKey = GlobalKey<FormState>();
  final _firstName = TextEditingController();
  final _lastName = TextEditingController();
  final _current = TextEditingController();
  final _next = TextEditingController();
  final _confirm = TextEditingController();
  String _email = '';
  bool _loading = true;
  bool _saving = false;
  bool _changePassword = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    for (final c in [_firstName, _lastName, _current, _next, _confirm]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final p = await Api.myProfile();
      _firstName.text = p.firstName;
      _lastName.text = p.lastName;
      _email = p.email;
    } on ApiException catch (e) {
      _error = e.message;
    }
    if (mounted) setState(() => _loading = false);
  }

  void _toast(String message) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));

  Future<void> _saveProfile() async {
    if (!_profileKey.currentState!.validate()) return;
    setState(() => _saving = true);
    try {
      await Api.updateProfile(_firstName.text.trim(), _lastName.text.trim());
      _toast('Profil je uspješno sačuvan.');
    } on ApiException catch (e) {
      _toast(e.message);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _savePassword() async {
    if (!_passwordKey.currentState!.validate()) return;
    setState(() => _saving = true);
    try {
      await Api.changePassword(_current.text, _next.text);
      _current.clear();
      _next.clear();
      _confirm.clear();
      setState(() => _changePassword = false);
      _toast('Lozinka je uspješno promijenjena.');
    } on ApiException catch (e) {
      _toast(e.message);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  String? _required(String? v, String label) =>
      (v == null || v.trim().isEmpty) ? '$label je obavezno.' : null;

  String? _validateNew(String? v) {
    final value = v ?? '';
    if (value.length < 8 ||
        !RegExp(r'[A-Z]').hasMatch(value) ||
        !RegExp(r'[a-z]').hasMatch(value) ||
        !RegExp(r'\d').hasMatch(value)) {
      return 'Lozinka mora imati najmanje 8 znakova, uključujući veliko slovo, malo slovo i broj.';
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Uredi profil')),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (_error != null)
                    Text(_error!, style: const TextStyle(color: Colors.red)),
                  Form(
                    key: _profileKey,
                    child: Column(
                      children: [
                        TextFormField(
                          initialValue: _email,
                          enabled: false,
                          decoration: const InputDecoration(
                              labelText: 'Email', border: OutlineInputBorder()),
                        ),
                        const SizedBox(height: 16),
                        TextFormField(
                          controller: _firstName,
                          decoration: const InputDecoration(
                              labelText: 'Ime', border: OutlineInputBorder()),
                          validator: (v) => _required(v, 'Ime'),
                        ),
                        const SizedBox(height: 16),
                        TextFormField(
                          controller: _lastName,
                          decoration: const InputDecoration(
                              labelText: 'Prezime', border: OutlineInputBorder()),
                          validator: (v) => _required(v, 'Prezime'),
                        ),
                        const SizedBox(height: 16),
                        SizedBox(
                          width: double.infinity,
                          child: FilledButton(
                            onPressed: _saving ? null : _saveProfile,
                            child: const Text('Sačuvaj profil'),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const Divider(height: 40),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Izmijeni lozinku'),
                    value: _changePassword,
                    onChanged: (v) => setState(() => _changePassword = v),
                  ),
                  if (_changePassword)
                    Form(
                      key: _passwordKey,
                      child: Column(
                        children: [
                          TextFormField(
                            controller: _current,
                            obscureText: true,
                            decoration: const InputDecoration(
                                labelText: 'Trenutna lozinka',
                                border: OutlineInputBorder()),
                            validator: (v) => (v == null || v.isEmpty)
                                ? 'Trenutna lozinka je obavezna.'
                                : null,
                          ),
                          const SizedBox(height: 16),
                          TextFormField(
                            controller: _next,
                            obscureText: true,
                            decoration: const InputDecoration(
                                labelText: 'Nova lozinka',
                                border: OutlineInputBorder()),
                            validator: _validateNew,
                          ),
                          const SizedBox(height: 16),
                          TextFormField(
                            controller: _confirm,
                            obscureText: true,
                            decoration: const InputDecoration(
                                labelText: 'Potvrda nove lozinke',
                                border: OutlineInputBorder()),
                            validator: (v) => v == _next.text
                                ? null
                                : 'Lozinke se ne podudaraju.',
                          ),
                          const SizedBox(height: 16),
                          SizedBox(
                            width: double.infinity,
                            child: FilledButton(
                              onPressed: _saving ? null : _savePassword,
                              child: const Text('Promijeni lozinku'),
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
    );
  }
}