import 'package:flutter/material.dart';

import 'incidents_page.dart';
import 'karts_page.dart';
import 'maintenance_page.dart';

class KartsMaintenanceScreen extends StatelessWidget {
  const KartsMaintenanceScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 3,
      child: Column(
        children: const [
          TabBar(tabs: [
            Tab(text: 'Kartovi'),
            Tab(text: 'Održavanje'),
            Tab(text: 'Incidenti'),
          ]),
          Expanded(
            child: TabBarView(children: [
              KartsPage(),
              MaintenancePage(),
              IncidentsPage(),
            ]),
          ),
        ],
      ),
    );
  }
}