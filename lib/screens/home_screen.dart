import 'package:flutter/material.dart';
import '../models/app_models.dart';
import '../services/storage_service.dart';
import '../widgets/floating_calc.dart';
import '../widgets/gemini_sheet.dart';
import 'profile_screen.dart';
import 'subject_screen.dart';

class HomeScreen extends StatefulWidget {
  final StorageService storage;
  final List<SubjectData> subjects;

  const HomeScreen({
    super.key,
    required this.storage,
    required this.subjects,
  });

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  bool _showCalc = false;

  void _openSubject(SubjectData subject, {LastSolvedRef? jumpTo}) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => SubjectScreen(
          subject: subject,
          storage: widget.storage,
          initialJump: jumpTo,
        ),
      ),
    );
  }

  void _openLastSolved() {
    final ref = widget.storage.lastSolved;
    if (ref == null) return;
    final subj = widget.subjects.firstWhere(
      (s) => s.subjectId == ref.subjectId,
      orElse: () => widget.subjects.first,
    );
    _openSubject(subj, jumpTo: ref);
  }

  Color _subjectColor(String id) {
    switch (id) {
      case 'physics':
        return const Color(0xFF2563EB);
      case 'math':
        return const Color(0xFF7C3AED);
      case 'russian':
        return const Color(0xFF059669);
      default:
        return const Color(0xFF2563EB);
    }
  }

  IconData _subjectIcon(String id) {
    switch (id) {
      case 'physics':
        return Icons.bolt;
      case 'math':
        return Icons.functions;
      case 'russian':
        return Icons.menu_book;
      default:
        return Icons.school;
    }
  }

  @override
  Widget build(BuildContext context) {
    final totalAll = widget.subjects.fold<int>(
      0,
      (sum, s) => sum + s.allProblems.length,
    );

    return AnimatedBuilder(
      animation: widget.storage,
      builder: (context, _) {
        final solvedAll = widget.storage.solvedIds.length;
        final overallProgress =
            totalAll == 0 ? 0.0 : (solvedAll / totalAll).clamp(0.0, 1.0);

        return Scaffold(
          appBar: AppBar(
            title: const Text('ЦЭ / ЦТ Подготовка 2026'),
            actions: [
              if (widget.storage.lastSolved != null)
                TextButton.icon(
                  onPressed: _openLastSolved,
                  icon: const Icon(Icons.undo, size: 18),
                  label: const Text('Последнее'),
                ),
              IconButton(
                tooltip: 'Калькулятор',
                icon: const Icon(Icons.calculate_outlined),
                onPressed: () => setState(() => _showCalc = !_showCalc),
              ),
              IconButton(
                tooltip: 'ИИ-репетитор',
                icon: const Icon(Icons.auto_awesome),
                onPressed: () => showModalBottomSheet(
                  context: context,
                  isScrollControlled: true,
                  builder: (_) => GeminiTutorSheet(storage: widget.storage),
                ),
              ),
              IconButton(
                tooltip: 'Профиль',
                icon: const Icon(Icons.account_circle_outlined),
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => ProfileScreen(
                      storage: widget.storage,
                      totalProblemsAll: totalAll,
                    ),
                  ),
                ),
              ),
            ],
          ),
          body: Stack(
            children: [
              ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  Container(
                    padding: const EdgeInsets.all(18),
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        colors: [Color(0xFF1E293B), Color(0xFF334155)],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                      borderRadius: BorderRadius.circular(18),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Привет, ${widget.storage.profileName}!',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 20,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          'Общий прогресс: $solvedAll / $totalAll задач · Цель: ${widget.storage.targetScore} б.',
                          style: const TextStyle(
                            color: Colors.white70,
                            fontSize: 13,
                          ),
                        ),
                        const SizedBox(height: 12),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(6),
                          child: LinearProgressIndicator(
                            value: overallProgress,
                            minHeight: 8,
                            backgroundColor: Colors.white24,
                            valueColor: const AlwaysStoppedAnimation(
                              Color(0xFF38BDF8),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 18),
                  const Text(
                    'Выберите предмет',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 10),
                  ...widget.subjects.map((subj) {
                    final allProbs = subj.allProblems;
                    final doneCount = allProbs
                        .where((p) => widget.storage.isSolved(p.id))
                        .length;
                    final frac = allProbs.isEmpty
                        ? 0.0
                        : (doneCount / allProbs.length).clamp(0.0, 1.0);
                    final color = _subjectColor(subj.subjectId);
                    final bestSuper =
                        widget.storage.superTestBest[subj.subjectId];
                    final passedMini = subj.sections
                        .where((sec) => widget.storage
                            .isMiniTestPassed(subj.subjectId, sec.id))
                        .length;

                    return Card(
                      margin: const EdgeInsets.only(bottom: 12),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(14),
                        onTap: () => _openSubject(subj),
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Container(
                                    padding: const EdgeInsets.all(10),
                                    decoration: BoxDecoration(
                                      color: color.withOpacity(0.12),
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                    child: Icon(
                                      _subjectIcon(subj.subjectId),
                                      color: color,
                                      size: 26,
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          subj.title,
                                          style: const TextStyle(
                                            fontSize: 17,
                                            fontWeight: FontWeight.bold,
                                          ),
                                        ),
                                        Text(
                                          subj.subtitle,
                                          style: const TextStyle(
                                            fontSize: 13,
                                            color: Color(0xFF64748B),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  const Icon(Icons.chevron_right),
                                ],
                              ),
                              const SizedBox(height: 12),
                              ClipRRect(
                                borderRadius: BorderRadius.circular(5),
                                child: LinearProgressIndicator(
                                  value: frac,
                                  minHeight: 7,
                                  backgroundColor: const Color(0xFFE2E8F0),
                                  valueColor: AlwaysStoppedAnimation(color),
                                ),
                              ),
                              const SizedBox(height: 8),
                              Wrap(
                                spacing: 10,
                                children: [
                                  Text(
                                    'Задачи: $doneCount/${allProbs.length}',
                                    style: const TextStyle(fontSize: 12),
                                  ),
                                  Text(
                                    'Мини-тесты: $passedMini/${subj.sections.length}',
                                    style: const TextStyle(fontSize: 12),
                                  ),
                                  if (bestSuper != null)
                                    Text(
                                      'Супертест: $bestSuper/100',
                                      style: TextStyle(
                                        fontSize: 12,
                                        color: color,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ),
                    );
                  }),
                ],
              ),
              if (_showCalc)
                FloatingCalculator(
                  onClose: () => setState(() => _showCalc = false),
                ),
            ],
          ),
        );
      },
    );
  }
}
