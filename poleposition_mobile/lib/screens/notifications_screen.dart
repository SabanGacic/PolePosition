import 'package:flutter/material.dart';

import '../core/api_client.dart';
import '../core/formatters.dart';
import '../models/models.dart';
import '../services/api.dart';

class NotificationsScreen extends StatefulWidget {
  const NotificationsScreen({super.key});

  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> {
  final List<NotificationDto> _items = [];
  int _page = 1;
  bool _hasMore = false;
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load(reset: true);
  }

  Future<void> _load({bool reset = false}) async {
    if (reset) {
      _page = 1;
      _items.clear();
    }
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final r = await Api.notifications(page: _page);
      setState(() {
        _items.addAll(r.items);
        _hasMore = r.hasMore;
      });
    } on ApiException catch (e) {
      setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _markAll() async {
    try {
      await Api.markAllNotificationsRead();
      _load(reset: true);
    } on ApiException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
    }
  }

  Future<void> _open(NotificationDto n) async {
    if (!n.isRead) {
      try {
        await Api.markNotificationRead(n.id);
      } catch (_) {}
      _load(reset: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Notifikacije'),
        actions: [
          IconButton(
            tooltip: 'Označi sve kao pročitano',
            icon: const Icon(Icons.done_all),
            onPressed: _markAll,
          ),
        ],
      ),
      body: _body(),
    );
  }

  Widget _body() {
    if (_error != null) return Center(child: Text(_error!));
    if (_items.isEmpty && _loading) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_items.isEmpty) return const Center(child: Text('Nemate notifikacija.'));
    return RefreshIndicator(
      onRefresh: () => _load(reset: true),
      child: ListView.builder(
        itemCount: _items.length + (_hasMore ? 1 : 0),
        itemBuilder: (context, i) {
          if (i == _items.length) {
            return Padding(
              padding: const EdgeInsets.all(12),
              child: Center(
                child: OutlinedButton(
                  onPressed: () {
                    _page++;
                    _load();
                  },
                  child: const Text('Učitaj još'),
                ),
              ),
            );
          }
          final n = _items[i];
          return ListTile(
            leading: Icon(
                n.isRead ? Icons.notifications_none : Icons.notifications_active,
                color: n.isRead ? Colors.grey : Colors.red),
            title: Text(n.title,
                style: TextStyle(
                    fontWeight: n.isRead ? FontWeight.normal : FontWeight.bold)),
            subtitle: Text('${n.text}\n${formatDateTime(n.createdAt)}'),
            isThreeLine: true,
            onTap: () => _open(n),
          );
        },
      ),
    );
  }
}