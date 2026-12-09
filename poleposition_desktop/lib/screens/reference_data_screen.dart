import 'package:flutter/material.dart';

import 'equipment_types_page.dart';
import 'session_types_page.dart';
import 'tracks_page.dart';

class ReferenceDataScreen extends StatelessWidget {
  const ReferenceDataScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 3,
      child: Column(
        children: const [
          TabBar(tabs: [
            Tab(text: 'Staze'),
            Tab(text: 'Tipovi sesija'),
            Tab(text: 'Oprema'),
          ]),
          Expanded(
            child: TabBarView(children: [
              TracksPage(),
              SessionTypesPage(),
              EquipmentTypesPage(),
            ]),
          ),
        ],
      ),
    );
  }
}