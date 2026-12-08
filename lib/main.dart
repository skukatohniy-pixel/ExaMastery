import 'package:flutter/material.dart';
import 'models/app_models.dart';
import 'screens/home_screen.dart';
import 'services/storage_service.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final storage = StorageService();
  await storage.init();

  final subjects = await Future.wait([
    SubjectData.loadAsset('assets/data/physics.json'),
    SubjectData.loadAsset('assets/data/math.json'),
    SubjectData.loadAsset('assets/data/russian.json'),
  ]);

  runApp(CtPrepApp(storage: storage, subjects: subjects));
}

class CtPrepApp extends StatelessWidget {
  final StorageService storage;
  final List<SubjectData> subjects;

  const CtPrepApp({
    super.key,
    required this.storage,
    required this.subjects,
  });

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'ЦЭ / ЦТ Подготовка 2026',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF2563EB),
          brightness: Brightness.light,
        ),
        scaffoldBackgroundColor: const Color(0xFFF8FAFC),
        cardTheme: CardThemeData(
          elevation: 0,
          color: Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
            side: const BorderSide(color: Color(0xFFE2E8F0)),
          ),
        ),
      ),
      home: HomeScreen(storage: storage, subjects: subjects),
    );
  }
}
