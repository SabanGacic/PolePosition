import 'package:flutter/material.dart';

import '../core/api_client.dart';
import '../models/models.dart';
import '../services/api.dart';

class RecommendationsScreen extends StatefulWidget {
  const RecommendationsScreen({super.key});

  @override
  State<RecommendationsScreen> createState() => _RecommendationsScreenState();
}

class _RecommendationsScreenState extends State<RecommendationsScreen> {
  List<LookupDto> _tracks = [];
  int? _trackId;
  List<RecommendationDto> _items = [];
  bool _loading = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    Api.tracks().then((t) {
      if (!mounted) return;
      setState(() => _tracks = t);
      if (t.isNotEmpty) {
        _trackId = t.first.id;
        _load();
      }
    }).catchError((e) {
      if (mounted) setState(() => _error = e.toString());
    });
  }

  Future<void> _load() async {
    if (_trackId == null) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final r = await Api.recommendations(_trackId!);
      setState(() => _items = r);
    } on ApiException catch (e) {
      setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.all(12),
          child: DropdownButtonFormField<int>(
            initialValue: _trackId,
            isExpanded: true,
            decoration: const InputDecoration(
                labelText: 'Staza', border: OutlineInputBorder()),
            items: _tracks
                .map((t) => DropdownMenuItem(value: t.id, child: Text(t.name)))
                .toList(),
            onChanged: (v) {
              setState(() => _trackId = v);
              _load();
            },
          ),
        ),
        Expanded(child: _body()),
      ],
    );
  }

  Widget _body() {
    if (_loading) return const Center(child: CircularProgressIndicator());
    if (_error != null) return Center(child: Text(_error!));
    if (_items.isEmpty) {
      return const Center(
          child: Padding(
        padding: EdgeInsets.all(24),
        child: Text(
            'Za ovu stazu još nema preporuka. Odvozite nekoliko termina da bismo vam mogli preporučiti sesiju.',
            textAlign: TextAlign.center),
      ));
    }
    return ListView(
      children: _items.map((r) {
        final personal = r.source == 'ContentBased';
        return Card(
          margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          child: ListTile(
            leading: Icon(personal ? Icons.person_search : Icons.trending_up,
                color: Colors.red),
            title: Text(r.sessionTypeName),
            subtitle: Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(
                  '${personal ? 'Prema vašim rezultatima' : 'Popularno'}\n${r.reason}'),
            ),
            isThreeLine: true,
          ),
        );
      }).toList(),
    );
  }
}