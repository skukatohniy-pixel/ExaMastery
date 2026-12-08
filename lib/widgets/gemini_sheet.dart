import 'package:flutter/material.dart';
import '../services/gemini_service.dart';
import '../services/storage_service.dart';

class GeminiTutorSheet extends StatefulWidget {
  final StorageService storage;
  final String? initialContext;

  const GeminiTutorSheet({
    super.key,
    required this.storage,
    this.initialContext,
  });

  @override
  State<GeminiTutorSheet> createState() => _GeminiTutorSheetState();
}

class _GeminiTutorSheetState extends State<GeminiTutorSheet> {
  final _ctrl = TextEditingController();
  final List<_ChatMsg> _messages = [];
  bool _loading = false;

  @override
  void initState() {
    super.initState();
    if (widget.initialContext != null && widget.initialContext!.isNotEmpty) {
      _messages.add(_ChatMsg(
        isUser: false,
        text: 'Я вижу текущую задачу. Спросите, что именно подсказать — формулу, первый шаг или проверку!',
      ));
    } else {
      _messages.add(_ChatMsg(
        isUser: false,
        text: 'Привет! Я ИИ-репетитор по физике, математике и русскому языку (ЦЭ/ЦТ). Задайте любой вопрос.',
      ));
    }
  }

  Future<void> _send() async {
    final text = _ctrl.text.trim();
    if (text.isEmpty || _loading) return;
    _ctrl.clear();
    setState(() {
      _messages.add(_ChatMsg(isUser: true, text: text));
      _loading = true;
    });

    final reply = await GeminiService.ask(
      apiKey: widget.storage.geminiApiKey,
      prompt: text,
      systemContext: widget.initialContext ??
          'Ты опытный репетитор по подготовке к ЦЭ/ЦТ (Беларусь). Отвечай кратко, по шагам и на русском языке.',
    );

    if (!mounted) return;
    setState(() {
      _loading = false;
      _messages.add(_ChatMsg(isUser: false, text: reply));
    });
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;
    return Padding(
      padding: EdgeInsets.only(bottom: bottomInset),
      child: SizedBox(
        height: MediaQuery.of(context).size.height * 0.72,
        child: Column(
          children: [
            Container(
              padding: const EdgeInsets.fromLTRB(16, 12, 8, 12),
              decoration: const BoxDecoration(
                border: Border(bottom: BorderSide(color: Color(0xFFE2E8F0))),
              ),
              child: Row(
                children: [
                  const Icon(Icons.auto_awesome, color: Color(0xFF2563EB)),
                  const SizedBox(width: 8),
                  const Expanded(
                    child: Text(
                      'ИИ-репетитор Gemini',
                      style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close),
                    onPressed: () => Navigator.pop(context),
                  ),
                ],
              ),
            ),
            Expanded(
              child: ListView.builder(
                padding: const EdgeInsets.all(12),
                itemCount: _messages.length,
                itemBuilder: (_, i) {
                  final m = _messages[i];
                  return Align(
                    alignment:
                        m.isUser ? Alignment.centerRight : Alignment.centerLeft,
                    child: Container(
                      margin: const EdgeInsets.only(bottom: 8),
                      padding: const EdgeInsets.all(12),
                      constraints: BoxConstraints(
                        maxWidth: MediaQuery.of(context).size.width * 0.8,
                      ),
                      decoration: BoxDecoration(
                        color: m.isUser
                            ? const Color(0xFF2563EB)
                            : const Color(0xFFF1F5F9),
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: SelectableText(
                        m.text,
                        style: TextStyle(
                          color: m.isUser ? Colors.white : const Color(0xFF0F172A),
                          fontSize: 14,
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
            if (_loading)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 6),
                child: LinearProgressIndicator(minHeight: 2),
              ),
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 6, 12, 12),
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _ctrl,
                      textInputAction: TextInputAction.send,
                      onSubmitted: (_) => _send(),
                      decoration: InputDecoration(
                        hintText: 'Спросить подсказку или разбор...',
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                        contentPadding: const EdgeInsets.symmetric(
                            horizontal: 12, vertical: 10),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  IconButton.filled(
                    onPressed: _loading ? null : _send,
                    icon: const Icon(Icons.send),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ChatMsg {
  final bool isUser;
  final String text;
  _ChatMsg({required this.isUser, required this.text});
}
