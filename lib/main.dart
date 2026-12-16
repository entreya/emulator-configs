import 'package:material_ui/material_ui.dart';

import 'src/app_controller.dart';
import 'src/sdk.dart';
import 'src/ui/home_page.dart';

void main() {
  final controller = AppController(sdk: AndroidSdk.detect())..start();
  runApp(EmulatorConfigsApp(controller: controller));
}

class EmulatorConfigsApp extends StatelessWidget {
  const EmulatorConfigsApp({super.key, required this.controller});

  final AppController controller;

  @override
  Widget build(BuildContext context) {
    const seed = Color(0xFF3DDC84); // Android green
    return MaterialApp(
      title: 'Emulator Configs',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(colorSchemeSeed: seed, brightness: Brightness.light),
      darkTheme: ThemeData(colorSchemeSeed: seed, brightness: Brightness.dark),
      home: HomePage(controller: controller),
    );
  }
}
