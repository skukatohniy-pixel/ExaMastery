import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../models/app_models.dart';
import '../services/storage_service.dart';
import '../widgets/floating_calc.dart';
import '../widgets/gemini_sheet.dart';
import '../widgets/smart_scratchpad.dart';

class SubjectScreen extends StatefulWidget {
  final SubjectData subject;
  final StorageService storage;
  final LastSolvedRef? initialJump;

  const SubjectScreen({
    super.key,
    required this.subject,
    required this.storage,
    this.initialJump,
  });

  @override
  State<SubjectScreen> createState() => _SubjectScreenState();
}

class _SubjectScreenState extends State<SubjectScreen> {
  int _secIdx = 0;
  int _folderIdx = 0;
  int _tabIdx = 1; // 0 = Теория, 1 = Практика, 2 = Мини-тест
  String _diffFilter = 'all';
  bool _showCalc = false;
  bool _showScratchpad = false;

  final Map<String, TextEditingController> _controllers = {};

  @override
  void initState() {
    super.initState();
    if (widget.initialJump != null) {
      final sIdx = widget.subject.sections
          .indexWhere((s) => s.id == widget.initialJump!.sectionId);
      if (sIdx >= 0) {
        _secIdx = sIdx;
        final fIdx = widget.subject.sections[sIdx].folders
            .indexWhere((f) => f.id == widget.initialJump!.folderId);
        if (fIdx >= 0) _folderIdx = fIdx;
      }
    }
  }

  @override
  void dispose() {
    for (final c in _controllers.values) {
      c.dispose();
    }
    super.dispose();
  }

  TextEditingController _ctrlFor(String pid, String? existing) {
    return _controllers.putIfAbsent(
      pid,
      () => TextEditingController(text: existing ?? ''),
    );
  }

  SubjectSection get _currentSec => widget.subject.sections[_secIdx];
  SubjectFolder get _currentFolder =>
      _currentSec.folders[_folderIdx.clamp(0, _currentSec.folders.length - 1)];

  bool get _allMiniTestsPassed {
    return widget.subject.sections.every(
      (s) => widget.storage.isMiniTestPassed(widget.subject.subjectId, s.id),
    );
  }

  void _openSuperTest() {
    if (!_allMiniTestsPassed) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Супертест откроется после прохождения всех мини-тестов раздела на ≥ 90%!',
          ),
        ),
      );
      return;
    }
    final pool = List<ProblemItem>.from(widget.subject.allProblems);
    pool.shuffle(math.Random());
    final selected = pool.take(30).toList();
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => _ExamRunnerScreen(
          title: 'Супертест: ${widget.subject.title}',
          durationMinutes: 90,
          items: selected
              .asMap()
              .entries
              .map((e) => MiniTestItem(
                    id: 'super_${e.key + 1}',
                    num: '№${e.key + 1}',
                    part: e.value.options.isNotEmpty ? 'A' : 'B',
                    text: e.value.text,
                    options: e.value.options,
                    answer: e.value.answer,
                    solution: e.value.solution,
                  ))
              .toList(),
          onFinish: (correctCount, total) async {
            final rikz = total == 0 ? 0 : (correctCount * 100 / total).round();
            await widget.storage
                .recordSuperTestBest(widget.subject.subjectId, rikz);
            return 'Результат Супертеста: $correctCount из $total ($rikz баллов РИКЗ)';
          },
        ),
      ),
    );
  }

  void _startMiniTest(SubjectSection sec) {
    final secProbs = sec.allProblems;
    final solvedCount =
        secProbs.where((p) => widget.storage.isSolved(p.id)).length;
    if (solvedCount < secProbs.length) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Сначала решите все задачи раздела ($solvedCount/${secProbs.length})!',
          ),
        ),
      );
      return;
    }
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => _ExamRunnerScreen(
          title: 'Мини-тест: ${sec.title}',
          durationMinutes: 20,
          items: sec.minitest,
          onFinish: (correctCount, total) async {
            final pct = total == 0 ? 0 : (correctCount * 100 / total).round();
            await widget.storage.recordMiniTestResult(
              subjectId: widget.subject.subjectId,
              sectionId: sec.id,
              percent: pct,
              sectionProblemIds: secProbs.map((p) => p.id).toList(),
            );
            if (pct >= 90) {
              return 'Мини-тест сдан! $correctCount/$total ($pct%). Раздел зачтён!';
            }
            return 'Набрано $pct% (< 90%). Прогресс раздела обнулён — повторите задачи и попробуйте снова!';
          },
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: widget.storage,
      builder: (context, _) {
        final sec = _currentSec;
        final folder = _currentFolder;
        final secProbs = sec.allProblems;
        final secSolved =
            secProbs.where((p) => widget.storage.isSolved(p.id)).length;
        final secComplete = secProbs.isNotEmpty && secSolved >= secProbs.length;
        final miniPassed =
            widget.storage.isMiniTestPassed(widget.subject.subjectId, sec.id);

        return Scaffold(
          appBar: AppBar(
            title: Text(widget.subject.title),
            actions: [
              IconButton(
                tooltip: 'Супертест',
                icon: Icon(
                  _allMiniTestsPassed ? Icons.emoji_events : Icons.lock_outline,
                  color: _allMiniTestsPassed ? Colors.amber[700] : null,
                ),
                onPressed: _openSuperTest,
              ),
              IconButton(
                tooltip: 'Черновик',
                icon: Icon(
                  Icons.draw_outlined,
                  color: _showScratchpad ? const Color(0xFF2563EB) : null,
                ),
                onPressed: () =>
                    setState(() => _showScratchpad = !_showScratchpad),
              ),
              IconButton(
                tooltip: 'Калькулятор',
                icon: Icon(
                  Icons.calculate_outlined,
                  color: _showCalc ? const Color(0xFF2563EB) : null,
                ),
                onPressed: () => setState(() => _showCalc = !_showCalc),
              ),
              IconButton(
                tooltip: 'ИИ-репетитор',
                icon: const Icon(Icons.auto_awesome),
                onPressed: () => showModalBottomSheet(
                  context: context,
                  isScrollControlled: true,
                  builder: (_) => GeminiTutorSheet(
                    storage: widget.storage,
                    initialContext:
                        'Предмет: ${widget.subject.title}. Раздел: ${sec.title}. Подтема: ${folder.title}.',
                  ),
                ),
              ),
            ],
          ),
          body: Stack(
            children: [
              Column(
                children: [
                  // Выбор раздела
                  SizedBox(
                    height: 46,
                    child: ListView.separated(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 6),
                      scrollDirection: Axis.horizontal,
                      itemCount: widget.subject.sections.length,
                      separatorBuilder: (_, __) => const SizedBox(width: 6),
                      itemBuilder: (_, i) {
                        final s = widget.subject.sections[i];
                        final selected = i == _secIdx;
                        final passed = widget.storage
                            .isMiniTestPassed(widget.subject.subjectId, s.id);
                        return ChoiceChip(
                          label: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              if (passed)
                                const Padding(
                                  padding: EdgeInsets.only(right: 4),
                                  child: Icon(Icons.check_circle,
                                      size: 15, color: Colors.green),
                                ),
                              Text(s.title, overflow: TextOverflow.ellipsis),
                            ],
                          ),
                          selected: selected,
                          onSelected: (_) => setState(() {
                            _secIdx = i;
                            _folderIdx = 0;
                          }),
                        );
                      },
                    ),
                  ),

                  // Папки (подтемы), если их > 1
                  if (sec.folders.length > 1)
                    SizedBox(
                      height: 40,
                      child: ListView.separated(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 12, vertical: 4),
                        scrollDirection: Axis.horizontal,
                        itemCount: sec.folders.length,
                        separatorBuilder: (_, __) => const SizedBox(width: 6),
                        itemBuilder: (_, i) {
                          final f = sec.folders[i];
                          return FilterChip(
                            label: Text(
                              f.title,
                              style: const TextStyle(fontSize: 12),
                            ),
                            selected: i == _folderIdx,
                            onSelected: (_) => setState(() => _folderIdx = i),
                          );
                        },
                      ),
                    ),

                  // Переключатель Теория / Практика / Мини-тест
                  Padding(
                    padding: const EdgeInsets.fromLTRB(12, 4, 12, 6),
                    child: SegmentedButton<int>(
                      segments: [
                        const ButtonSegment(
                          value: 0,
                          icon: Icon(Icons.menu_book, size: 17),
                          label: Text('Теория'),
                        ),
                        ButtonSegment(
                          value: 1,
                          icon: const Icon(Icons.edit_note, size: 17),
                          label: Text('Задачи ($secSolved/${secProbs.length})'),
                        ),
                        ButtonSegment(
                          value: 2,
                          icon: Icon(
                            miniPassed
                                ? Icons.verified
                                : (secComplete ? Icons.timer : Icons.lock),
                            size: 17,
                          ),
                          label: const Text('Мини-тест'),
                        ),
                      ],
                      selected: {_tabIdx},
                      onSelectionChanged: (s) =>
                          setState(() => _tabIdx = s.first),
                    ),
                  ),

                  if (_showScratchpad)
                    const Padding(
                      padding: EdgeInsets.fromLTRB(12, 0, 12, 8),
                      child: SmartScratchpad(height: 195),
                    ),

                  Expanded(
                    child: _tabIdx == 0
                        ? _buildTheoryTab(folder)
                        : _tabIdx == 1
                            ? _buildPracticeTab(sec, folder)
                            : _buildMiniTestTab(
                                sec, secComplete, secSolved, secProbs.length),
                  ),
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

  Widget _buildTheoryTab(SubjectFolder folder) {
    if (folder.theory.isEmpty) {
      return const Center(
        child: Text('Для этой подтемы теоретические карточки отсутствуют.'),
      );
    }
    return ListView.builder(
      padding: const EdgeInsets.all(12),
      itemCount: folder.theory.length,
      itemBuilder: (_, i) {
        final t = folder.theory[i];
        final isEx = t.type == 'example';
        final isLife = t.type == 'lifehack';
        return Card(
          margin: const EdgeInsets.only(bottom: 10),
          color: isEx
              ? const Color(0xFFF0FDF4)
              : isLife
                  ? const Color(0xFFFFFBEB)
                  : Colors.white,
          child: ExpansionTile(
            initiallyExpanded: i == 0,
            leading: Icon(
              isEx
                  ? Icons.lightbulb_outline
                  : isLife
                      ? Icons.tips_and_updates_outlined
                      : Icons.article_outlined,
              color: isEx
                  ? Colors.green[700]
                  : isLife
                      ? Colors.amber[800]
                      : const Color(0xFF2563EB),
            ),
            title: Text(
              t.title,
              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
            ),
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: SelectableText(
                    t.body,
                    style: const TextStyle(fontSize: 14, height: 1.45),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildPracticeTab(SubjectSection sec, SubjectFolder folder) {
    final diffs = [
      ('all', 'Все'),
      ('easy', 'Лёгкий'),
      ('medium', 'Средний'),
      ('hard', 'Сложный'),
      ('ct', 'ЦЭ/ЦТ'),
    ];

    final filtered = folder.problems
        .where((p) => _diffFilter == 'all' || p.diff == _diffFilter)
        .toList();

    return Column(
      children: [
        SizedBox(
          height: 38,
          child: ListView.separated(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            scrollDirection: Axis.horizontal,
            itemCount: diffs.length,
            separatorBuilder: (_, __) => const SizedBox(width: 6),
            itemBuilder: (_, i) {
              final (code, label) = diffs[i];
              return ChoiceChip(
                label: Text(label, style: const TextStyle(fontSize: 12)),
                selected: _diffFilter == code,
                onSelected: (_) => setState(() => _diffFilter = code),
              );
            },
          ),
        ),
        const SizedBox(height: 6),
        Expanded(
          child: ListView.builder(
            padding: const EdgeInsets.fromLTRB(12, 4, 12, 24),
            itemCount: filtered.length,
            itemBuilder: (_, i) {
              final p = filtered[i];
              final solved = widget.storage.isSolved(p.id);
              final submitted = widget.storage.hasSubmitted(p.id);
              final prevAns = widget.storage.submittedAnswer(p.id);
              final ctrl = _ctrlFor(p.id, prevAns);

              return Card(
                margin: const EdgeInsets.only(bottom: 10),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                  side: BorderSide(
                    color: solved
                        ? Colors.green.shade400
                        : (submitted
                            ? Colors.orange.shade300
                            : const Color(0xFFE2E8F0)),
                    width: solved ? 1.5 : 1,
                  ),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 8, vertical: 3),
                            decoration: BoxDecoration(
                              color: solved
                                  ? Colors.green.shade50
                                  : const Color(0xFFF1F5F9),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              '${p.num} · ${_diffLabel(p.diff)}',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: solved
                                    ? Colors.green.shade800
                                    : const Color(0xFF334155),
                              ),
                            ),
                          ),
                          const Spacer(),
                          IconButton(
                            tooltip: 'Спросить ИИ по задаче',
                            iconSize: 20,
                            visualDensity: VisualDensity.compact,
                            icon: const Icon(Icons.auto_awesome,
                                color: Color(0xFF2563EB)),
                            onPressed: () => showModalBottomSheet(
                              context: context,
                              isScrollControlled: true,
                              builder: (_) => GeminiTutorSheet(
                                storage: widget.storage,
                                initialContext:
                                    'Задача (${widget.subject.title}): ${p.text}',
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      SelectableText(
                        p.text,
                        style: const TextStyle(fontSize: 14.5, height: 1.4),
                      ),
                      if (p.options.isNotEmpty) ...[
                        const SizedBox(height: 8),
                        ...p.options.map((opt) => Padding(
                              padding: const EdgeInsets.only(bottom: 3),
                              child: Text(
                                opt,
                                style: const TextStyle(
                                    fontSize: 13.5, color: Color(0xFF334155)),
                              ),
                            )),
                      ],
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Expanded(
                            child: TextField(
                              controller: ctrl,
                              decoration: InputDecoration(
                                hintText: p.options.isNotEmpty
                                    ? 'Номер ответа (например 2)'
                                    : 'Введите ответ',
                                isDense: true,
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(10),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          FilledButton(
                            onPressed: () async {
                              if (ctrl.text.trim().isEmpty) return;
                              final ok = await widget.storage.submitAnswer(
                                subjectId: widget.subject.subjectId,
                                sectionId: sec.id,
                                folderId: folder.id,
                                problemId: p.id,
                                label: '${widget.subject.title}: ${p.num}',
                                given: ctrl.text,
                                expected: p.answer,
                              );
                              if (!mounted) return;
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  duration: const Duration(seconds: 2),
                                  content: Text(ok
                                      ? 'Верно! Решение открыто.'
                                      : 'Неверно. Правильный ответ: ${p.answer}. Разбор открыт.'),
                                ),
                              );
                            },
                            child: const Text('Проверить'),
                          ),
                        ],
                      ),
                      // Решение строго скрыто до ответа пользователя!
                      if (submitted) ...[
                        const SizedBox(height: 10),
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: solved
                                ? const Color(0xFFF0FDF4)
                                : const Color(0xFFFFF7ED),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                solved
                                    ? '✓ Верно (Ответ: ${p.answer})'
                                    : '✗ Ваш ответ: $prevAns · Правильный: ${p.answer}',
                                style: TextStyle(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 13,
                                  color: solved
                                      ? Colors.green.shade800
                                      : Colors.deepOrange.shade800,
                                ),
                              ),
                              if (p.solution.isNotEmpty) ...[
                                const SizedBox(height: 4),
                                SelectableText(
                                  p.solution,
                                  style: const TextStyle(fontSize: 13),
                                ),
                              ],
                            ],
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _buildMiniTestTab(
    SubjectSection sec,
    bool secComplete,
    int solved,
    int total,
  ) {
    final score =
        widget.storage.miniTestScore(widget.subject.subjectId, sec.id);
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Card(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  secComplete ? Icons.timer_outlined : Icons.lock_outline,
                  size: 48,
                  color: secComplete ? const Color(0xFF2563EB) : Colors.grey,
                ),
                const SizedBox(height: 12),
                Text(
                  'Мини-тест: ${sec.title}',
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                      fontSize: 18, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 8),
                Text(
                  '${sec.minitest.length} заданий · 20 минут · Черновик.\n'
                  'Порог сдачи: ≥ 90%. Если набрать < 90%, прогресс темы обнуляется!',
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 13.5, color: Color(0xFF475569)),
                ),
                const SizedBox(height: 12),
                if (score != null)
                  Chip(
                    avatar: const Icon(Icons.verified, color: Colors.green),
                    label: Text('Сдано: $score%'),
                  )
                else
                  Text(
                    'Прогресс практики: $solved / $total задач',
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                const SizedBox(height: 16),
                FilledButton.icon(
                  onPressed: () => _startMiniTest(sec),
                  icon: const Icon(Icons.play_arrow),
                  label: Text(secComplete
                      ? 'Начать мини-тест'
                      : 'Доступно после 100% практики'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  String _diffLabel(String diff) {
    switch (diff) {
      case 'easy':
        return 'Лёгкий';
      case 'medium':
        return 'Средний';
      case 'hard':
        return 'Сложный';
      case 'ct':
        return 'ЦЭ/ЦТ';
      default:
        return diff;
    }
  }
}

class _ExamRunnerScreen extends StatefulWidget {
  final String title;
  final int durationMinutes;
  final List<MiniTestItem> items;
  final Future<String> Function(int correct, int total) onFinish;

  const _ExamRunnerScreen({
    required this.title,
    required this.durationMinutes,
    required this.items,
    required this.onFinish,
  });

  @override
  State<_ExamRunnerScreen> createState() => _ExamRunnerScreenState();
}

class _ExamRunnerScreenState extends State<_ExamRunnerScreen> {
  late int _secondsLeft;
  Timer? _timer;
  bool _finished = false;
  String? _summary;
  final Map<String, TextEditingController> _ctrls = {};
  bool _showScratchpad = true;

  @override
  void initState() {
    super.initState();
    _secondsLeft = widget.durationMinutes * 60;
    for (final it in widget.items) {
      _ctrls[it.id] = TextEditingController();
    }
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (_secondsLeft <= 1) {
        _submitExam();
      } else {
        setState(() => _secondsLeft--);
      }
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    for (final c in _ctrls.values) {
      c.dispose();
    }
    super.dispose();
  }

  String _norm(String s) => s
      .trim()
      .toLowerCase()
      .replaceAll(' ', '')
      .replaceAll(',', '.')
      .replaceAll('−', '-');

  Future<void> _submitExam() async {
    if (_finished) return;
    _timer?.cancel();
    int correct = 0;
    for (final it in widget.items) {
      final given = _norm(_ctrls[it.id]?.text ?? '');
      if (given.isNotEmpty && given == _norm(it.answer)) {
        correct++;
      }
    }
    final msg = await widget.onFinish(correct, widget.items.length);
    if (!mounted) return;
    setState(() {
      _finished = true;
      _summary = msg;
    });
  }

  @override
  Widget build(BuildContext context) {
    final mins = (_secondsLeft ~/ 60).toString().padLeft(2, '0');
    final secs = (_secondsLeft % 60).toString().padLeft(2, '0');

    return Scaffold(
      appBar: AppBar(
        title: Text(widget.title),
        actions: [
          Center(
            child: Padding(
              padding: const EdgeInsets.only(right: 8),
              child: Chip(
                label: Text('$mins:$secs',
                    style: const TextStyle(fontWeight: FontWeight.bold)),
              ),
            ),
          ),
          IconButton(
            tooltip: 'Черновик',
            icon: const Icon(Icons.draw_outlined),
            onPressed: () => setState(() => _showScratchpad = !_showScratchpad),
          ),
        ],
      ),
      body: Column(
        children: [
          if (_summary != null)
            Container(
              width: double.infinity,
              color: const Color(0xFFE0F2FE),
              padding: const EdgeInsets.all(14),
              child: Text(
                _summary!,
                style: const TextStyle(
                    fontWeight: FontWeight.bold, fontSize: 15),
              ),
            ),
          if (_showScratchpad && !_finished)
            const Padding(
              padding: EdgeInsets.fromLTRB(12, 8, 12, 4),
              child: SmartScratchpad(height: 185),
            ),
          Expanded(
            child: ListView.builder(
              padding: const EdgeInsets.all(12),
              itemCount: widget.items.length,
              itemBuilder: (_, i) {
                final it = widget.items[i];
                final ctrl = _ctrls[it.id]!;
                final isOk =
                    _finished && _norm(ctrl.text) == _norm(it.answer);
                return Card(
                  margin: const EdgeInsets.only(bottom: 10),
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${it.num} (Часть ${it.part})',
                          style: const TextStyle(
                              fontWeight: FontWeight.bold, fontSize: 13),
                        ),
                        const SizedBox(height: 6),
                        Text(it.text, style: const TextStyle(fontSize: 14)),
                        if (it.options.isNotEmpty) ...[
                          const SizedBox(height: 6),
                          ...it.options.map((o) => Text(o,
                              style: const TextStyle(fontSize: 13))),
                        ],
                        const SizedBox(height: 8),
                        TextField(
                          controller: ctrl,
                          enabled: !_finished,
                          decoration: InputDecoration(
                            hintText: 'Ваш ответ (проверка в конце теста)',
                            isDense: true,
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(10),
                            ),
                          ),
                        ),
                        if (_finished) ...[
                          const SizedBox(height: 8),
                          Text(
                            isOk
                                ? '✓ Верно (${it.answer})'
                                : '✗ Правильный ответ: ${it.answer}',
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              color: isOk ? Colors.green : Colors.red,
                            ),
                          ),
                          if (it.solution.isNotEmpty)
                            Text(it.solution,
                                style: const TextStyle(fontSize: 12.5)),
                        ],
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
          if (!_finished)
            Padding(
              padding: const EdgeInsets.all(12),
              child: SizedBox(
                width: double.infinity,
                child: FilledButton(
                  onPressed: _submitExam,
                  child: const Text('Завершить и проверить тест'),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
