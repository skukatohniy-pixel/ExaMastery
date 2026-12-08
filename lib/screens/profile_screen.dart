import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../services/storage_service.dart';

class ProfileScreen extends StatefulWidget {
  final StorageService storage;
  final int totalProblemsAll;

  const ProfileScreen({
    super.key,
    required this.storage,
    required this.totalProblemsAll,
  });

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  late TextEditingController _nameCtrl;
  late TextEditingController _apiCtrl;
  late double _target;
  bool _busy = false;
  bool _obscureKey = true;

  @override
  void initState() {
    super.initState();
    _nameCtrl = TextEditingController(text: widget.storage.profileName);
    _apiCtrl = TextEditingController(text: widget.storage.geminiApiKey);
    _target = widget.storage.targetScore.toDouble();
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _apiCtrl.dispose();
    super.dispose();
  }

  Future<void> _saveSettings() async {
    await widget.storage.updateProfile(
      name: _nameCtrl.text,
      target: _target.round(),
      apiKey: _apiCtrl.text,
    );
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Настройки профиля сохранены')),
    );
  }

  Future<void> _handleGoogleSignIn() async {
    setState(() => _busy = true);
    final err = await widget.storage.signInWithGoogle();
    if (!mounted) return;
    setState(() => _busy = false);
    if (err != null) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(err)));
    }
  }

  void _showBackupDialog() {
    final jsonText = widget.storage.exportBackupJson();
    final importCtrl = TextEditingController();
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Резервная копия прогресса (JSON)'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Скопируйте код ниже для переноса на другое устройство:',
                style: TextStyle(fontSize: 13),
              ),
              const SizedBox(height: 8),
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: const Color(0xFFF1F5F9),
                  borderRadius: BorderRadius.circular(8),
                ),
                constraints: const BoxConstraints(maxHeight: 140),
                child: SingleChildScrollView(
                  child: SelectableText(
                    jsonText,
                    style: const TextStyle(fontSize: 11, fontFamily: 'monospace'),
                  ),
                ),
              ),
              const SizedBox(height: 8),
              OutlinedButton.icon(
                onPressed: () {
                  Clipboard.setData(ClipboardData(text: jsonText));
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('JSON скопирован в буфер обмена')),
                  );
                },
                icon: const Icon(Icons.copy, size: 16),
                label: const Text('Копировать JSON'),
              ),
              const Divider(height: 20),
              const Text(
                'Или вставьте сохранённый JSON для восстановления:',
                style: TextStyle(fontSize: 13),
              ),
              const SizedBox(height: 6),
              TextField(
                controller: importCtrl,
                maxLines: 3,
                decoration: const InputDecoration(
                  border: OutlineInputBorder(),
                  hintText: '{ "solvedIds": [...] }',
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Закрыть'),
          ),
          FilledButton(
            onPressed: () async {
              try {
                await widget.storage.importBackupJson(importCtrl.text);
                if (!mounted) return;
                Navigator.pop(context);
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Прогресс восстановлен!')),
                );
              } catch (e) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text('Ошибка JSON: $e')),
                );
              }
            },
            child: const Text('Импортировать'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: widget.storage,
      builder: (context, _) {
        final s = widget.storage;
        final solved = s.solvedIds.length;
        final pct = widget.totalProblemsAll == 0
            ? 0
            : (solved * 100 / widget.totalProblemsAll).round();

        return Scaffold(
          appBar: AppBar(
            title: const Text('Профиль и синхронизация'),
          ),
          body: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Row(
                    children: [
                      CircleAvatar(
                        radius: 28,
                        backgroundColor: const Color(0xFFDBEAFE),
                        child: Text(
                          s.profileName.isNotEmpty
                              ? s.profileName[0].toUpperCase()
                              : 'А',
                          style: const TextStyle(
                            fontSize: 22,
                            fontWeight: FontWeight.bold,
                            color: Color(0xFF1D4ED8),
                          ),
                        ),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              s.profileName,
                              style: const TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              'Решено $solved из ${widget.totalProblemsAll} ($pct%) · Цель: ${s.targetScore} б.',
                              style: const TextStyle(
                                fontSize: 13,
                                color: Color(0xFF475569),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Облачная синхронизация (Google / Firebase)',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'Статус: ${s.syncStatus}',
                        style: const TextStyle(
                          fontSize: 13,
                          color: Color(0xFF334155),
                        ),
                      ),
                      const SizedBox(height: 12),
                      if (s.firebaseUser == null)
                        FilledButton.icon(
                          onPressed: _busy ? null : _handleGoogleSignIn,
                          icon: const Icon(Icons.login),
                          label: Text(_busy
                              ? 'Выполняется вход...'
                              : 'Войти через Google'),
                        )
                      else
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            FilledButton.icon(
                              onPressed: () async {
                                await s.pullFromCloud();
                                await s.pushToCloud();
                              },
                              icon: const Icon(Icons.sync),
                              label: const Text('Синхронизировать сейчас'),
                            ),
                            OutlinedButton.icon(
                              onPressed: s.signOut,
                              icon: const Icon(Icons.logout),
                              label: const Text('Выйти'),
                            ),
                          ],
                        ),
                      const SizedBox(height: 8),
                      OutlinedButton.icon(
                        onPressed: _showBackupDialog,
                        icon: const Icon(Icons.import_export),
                        label: const Text('Экспорт / Импорт JSON'),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Личные настройки и ИИ-репетитор',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        controller: _nameCtrl,
                        decoration: const InputDecoration(
                          labelText: 'Имя профиля',
                          border: OutlineInputBorder(),
                        ),
                      ),
                      const SizedBox(height: 14),
                      Text(
                        'Целевой балл на ЦЭ/ЦТ: ${_target.round()}',
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                      Slider(
                        value: _target,
                        min: 40,
                        max: 100,
                        divisions: 12,
                        label: _target.round().toString(),
                        onChanged: (v) => setState(() => _target = v),
                      ),
                      const SizedBox(height: 8),
                      TextField(
                        controller: _apiCtrl,
                        obscureText: _obscureKey,
                        decoration: InputDecoration(
                          labelText: 'Gemini API Key (для ИИ-репетитора)',
                          hintText: 'AIza...',
                          border: const OutlineInputBorder(),
                          suffixIcon: IconButton(
                            icon: Icon(_obscureKey
                                ? Icons.visibility
                                : Icons.visibility_off),
                            onPressed: () =>
                                setState(() => _obscureKey = !_obscureKey),
                          ),
                        ),
                      ),
                      const SizedBox(height: 14),
                      SizedBox(
                        width: double.infinity,
                        child: FilledButton(
                          onPressed: _saveSettings,
                          child: const Text('Сохранить настройки'),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
