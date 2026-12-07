import 'package:material_ui/material_ui.dart';
import 'services/database_service.dart';
import 'views/auth/login.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await DatabaseService.instance.database;

  runApp(const BengkelMotorApp());
}

class BengkelMotorApp extends StatelessWidget {
  const BengkelMotorApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Bengkel Motor Jaya',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF4F46E5)),
      ),
      home: const LoginView(),
    );
  }
}