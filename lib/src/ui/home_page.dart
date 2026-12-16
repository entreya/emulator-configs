import 'package:material_ui/material_ui.dart';

import '../app_controller.dart';
import 'avd_page.dart';
import 'devices_page.dart';

class HomePage extends StatefulWidget {
  const HomePage({super.key, required this.controller});

  final AppController controller;

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  int _tab = 0;

  @override
  Widget build(BuildContext context) {
    final c = widget.controller;
    return ListenableBuilder(
      listenable: c,
      builder: (context, _) {
        final running = c.devices.where((d) => d.isOnline).length;
        return Scaffold(
          body: Row(
            children: [
              NavigationRail(
                selectedIndex: _tab,
                onDestinationSelected: (i) => setState(() => _tab = i),
                labelType: NavigationRailLabelType.all,
                leading: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  child: Icon(Icons.phone_android, size: 32, color: Theme.of(context).colorScheme.primary),
                ),
                trailing: Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child: IconButton(tooltip: 'Refresh', onPressed: c.refresh, icon: const Icon(Icons.refresh)),
                ),
                destinations: [
                  const NavigationRailDestination(
                    icon: Icon(Icons.tune_outlined),
                    selectedIcon: Icon(Icons.tune),
                    label: Text('Emulators'),
                  ),
                  NavigationRailDestination(
                    icon: Badge(
                      isLabelVisible: running > 0,
                      label: Text('$running'),
                      child: const Icon(Icons.developer_mode_outlined),
                    ),
                    selectedIcon: const Icon(Icons.developer_mode),
                    label: const Text('Running'),
                  ),
                ],
              ),
              const VerticalDivider(width: 1),
              Expanded(
                child: Column(
                  children: [
                    if (c.error != null)
                      MaterialBanner(
                        content: Text(c.error!),
                        leading: const Icon(Icons.warning_amber),
                        actions: [TextButton(onPressed: c.refresh, child: const Text('Retry'))],
                      ),
                    Expanded(
                      child: c.loading && c.avds.isEmpty
                          ? const Center(child: CircularProgressIndicator())
                          : IndexedStack(
                              index: _tab,
                              children: [
                                AvdPage(controller: c),
                                DevicesPage(controller: c),
                              ],
                            ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
