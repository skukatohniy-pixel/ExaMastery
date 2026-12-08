import 'dart:math' as math;
import 'package:flutter/material.dart';

class FloatingCalculator extends StatefulWidget {
  final VoidCallback onClose;

  const FloatingCalculator({super.key, required this.onClose});

  @override
  State<FloatingCalculator> createState() => _FloatingCalculatorState();
}

class _FloatingCalculatorState extends State<FloatingCalculator> {
  Offset _pos = const Offset(24, 110);
  String _expr = '';
  String _result = '0';

  void _press(String tok) {
    setState(() {
      if (tok == 'C') {
        _expr = '';
        _result = '0';
      } else if (tok == '⌫') {
        if (_expr.isNotEmpty) {
          _expr = _expr.substring(0, _expr.length - 1);
        }
      } else if (tok == '=') {
        _evaluate();
      } else {
        _expr += tok;
      }
    });
  }

  void _evaluate() {
    try {
      final clean = _expr
          .replaceAll('×', '*')
          .replaceAll('÷', '/')
          .replaceAll('π', math.pi.toString())
          .replaceAll('−', '-');
      final val = _SimpleEval(clean).parse();
      if (val.isNaN || val.isInfinite) {
        _result = 'Ошибка';
      } else if (val == val.roundToDouble() && val.abs() < 1e12) {
        _result = val.toInt().toString();
      } else {
        _result = val.toStringAsFixed(6).replaceFirst(RegExp(r'\.?0+$'), '');
      }
    } catch (_) {
      _result = 'Ошибка';
    }
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.of(context).size;
    final clampedX = _pos.dx.clamp(8.0, math.max(8.0, size.width - 280));
    final clampedY = _pos.dy.clamp(40.0, math.max(40.0, size.height - 360));

    final buttons = [
      'C', '(', ')', '÷',
      '√(', 'sin(', 'cos(', '×',
      '7', '8', '9', '-',
      '4', '5', '6', '+',
      '1', '2', '3', '^',
      '0', '.', 'π', '=',
    ];

    return Positioned(
      left: clampedX,
      top: clampedY,
      child: Material(
        elevation: 12,
        borderRadius: BorderRadius.circular(18),
        color: const Color(0xFF0F172A),
        child: Container(
          width: 268,
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: const Color(0xFF334155)),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              GestureDetector(
                onPanUpdate: (d) {
                  setState(() {
                    _pos = Offset(clampedX + d.delta.dx, clampedY + d.delta.dy);
                  });
                },
                child: Container(
                  padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 6),
                  decoration: BoxDecoration(
                    color: const Color(0xFF1E293B),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.drag_indicator,
                          color: Colors.white54, size: 18),
                      const SizedBox(width: 4),
                      const Text(
                        'Калькулятор ЦТ',
                        style: TextStyle(
                            color: Colors.white70,
                            fontSize: 12,
                            fontWeight: FontWeight.w600),
                      ),
                      const Spacer(),
                      InkWell(
                        onTap: () => _press('⌫'),
                        child: const Padding(
                          padding: EdgeInsets.all(4),
                          child: Icon(Icons.backspace_outlined,
                              color: Colors.white70, size: 16),
                        ),
                      ),
                      InkWell(
                        onTap: widget.onClose,
                        child: const Padding(
                          padding: EdgeInsets.all(4),
                          child: Icon(Icons.close,
                              color: Colors.white70, size: 18),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 8),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: const Color(0xFF1E293B),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      _expr.isEmpty ? '0' : _expr,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(color: Colors.white60, fontSize: 13),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      _result,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 22,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 8),
              GridView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: buttons.length,
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 4,
                  mainAxisSpacing: 6,
                  crossAxisSpacing: 6,
                  childAspectRatio: 1.35,
                ),
                itemBuilder: (_, i) {
                  final b = buttons[i];
                  final isEq = b == '=';
                  final isOp = ['÷', '×', '-', '+', '^', 'C'].contains(b);
                  return ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      padding: EdgeInsets.zero,
                      backgroundColor: isEq
                          ? const Color(0xFF2563EB)
                          : isOp
                              ? const Color(0xFF334155)
                              : const Color(0xFF1E293B),
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                    onPressed: () => _press(b),
                    child: Text(
                      b,
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  );
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Простой рекурсивный парсер математических выражений (+ - * / ^ √ sin cos tan)
class _SimpleEval {
  final String s;
  int pos = 0;
  _SimpleEval(this.s);

  double parse() {
    final v = _parseExpr();
    return v;
  }

  void _skip() {
    while (pos < s.length && s[pos] == ' ') {
      pos++;
    }
  }

  double _parseExpr() {
    var x = _parseTerm();
    while (true) {
      _skip();
      if (pos < s.length && s[pos] == '+') {
        pos++;
        x += _parseTerm();
      } else if (pos < s.length && s[pos] == '-') {
        pos++;
        x -= _parseTerm();
      } else {
        return x;
      }
    }
  }

  double _parseTerm() {
    var x = _parsePower();
    while (true) {
      _skip();
      if (pos < s.length && s[pos] == '*') {
        pos++;
        x *= _parsePower();
      } else if (pos < s.length && s[pos] == '/') {
        pos++;
        x /= _parsePower();
      } else {
        return x;
      }
    }
  }

  double _parsePower() {
    var x = _parseFactor();
    _skip();
    if (pos < s.length && s[pos] == '^') {
      pos++;
      x = math.pow(x, _parsePower()).toDouble();
    }
    return x;
  }

  double _parseFactor() {
    _skip();
    if (pos < s.length && s[pos] == '+') {
      pos++;
      return _parseFactor();
    }
    if (pos < s.length && s[pos] == '-') {
      pos++;
      return -_parseFactor();
    }
    if (pos < s.length && s[pos] == '√') {
      pos++;
      return math.sqrt(_parseFactor());
    }
    for (final fn in ['sin', 'cos', 'tan']) {
      if (s.startsWith(fn, pos)) {
        pos += fn.length;
        final arg = _parseFactor() * math.pi / 180.0; // градусы для ЦТ
        if (fn == 'sin') return math.sin(arg);
        if (fn == 'cos') return math.cos(arg);
        return math.tan(arg);
      }
    }
    if (pos < s.length && s[pos] == '(') {
      pos++;
      final x = _parseExpr();
      _skip();
      if (pos < s.length && s[pos] == ')') pos++;
      return x;
    }
    final start = pos;
    while (pos < s.length &&
        (RegExp(r'[0-9.]').hasMatch(s[pos]))) {
      pos++;
    }
    if (start == pos) throw FormatException('Unexpected char at $pos');
    return double.parse(s.substring(start, pos));
  }
}
