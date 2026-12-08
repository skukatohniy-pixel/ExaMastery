import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart';

enum _ShapeKind { freehand, line, oval, smooth }

class _Stroke {
  List<Offset> points;
  final Color color;
  final double width;
  final bool isEraser;
  _ShapeKind kind;
  Rect? ovalRect;

  _Stroke({
    required this.points,
    required this.color,
    required this.width,
    this.isEraser = false,
    this.kind = _ShapeKind.freehand,
    this.ovalRect,
  });
}

class SmartScratchpad extends StatefulWidget {
  final double height;
  final bool isFullscreen;

  const SmartScratchpad({
    super.key,
    this.height = 220,
    this.isFullscreen = false,
  });

  @override
  State<SmartScratchpad> createState() => _SmartScratchpadState();
}

class _SmartScratchpadState extends State<SmartScratchpad> {
  final List<_Stroke> _strokes = [];
  _Stroke? _current;
  Color _color = const Color(0xFF1E293B);
  bool _eraser = false;
  Timer? _holdTimer;
  String? _snapToast;

  static const _palette = [
    Color(0xFF1E293B),
    Color(0xFF2563EB),
    Color(0xFFDC2626),
    Color(0xFF16A34A),
  ];

  @override
  void dispose() {
    _holdTimer?.cancel();
    super.dispose();
  }

  void _startHoldTimer() {
    _holdTimer?.cancel();
    _holdTimer = Timer(const Duration(milliseconds: 450), _trySnapCurrent);
  }

  void _trySnapCurrent() {
    final s = _current;
    if (s == null || s.isEraser || s.points.length < 6) return;

    final pts = s.points;
    final p0 = pts.first;
    final p1 = pts.last;
    final directDist = (p1 - p0).distance;

    double totalLen = 0;
    double minX = double.infinity, maxX = -double.infinity;
    double minY = double.infinity, maxY = -double.infinity;
    for (int i = 0; i < pts.length; i++) {
      final p = pts[i];
      if (p.dx < minX) minX = p.dx;
      if (p.dx > maxX) maxX = p.dx;
      if (p.dy < minY) minY = p.dy;
      if (p.dy > maxY) maxY = p.dy;
      if (i > 0) totalLen += (p - pts[i - 1]).distance;
    }

    if (totalLen < 24) return;
    final bboxDiag = math.hypot(maxX - minX, maxY - minY);

    // 1) Проверка на окружность / эллипс (замкнутый контур)
    if (directDist < bboxDiag * 0.35 && totalLen > bboxDiag * 2.1) {
      final w = maxX - minX;
      final h = maxY - minY;
      final ratio = w > h ? w / math.max(h, 1) : h / math.max(w, 1);
      Rect rect;
      String label;
      if (ratio < 1.25) {
        final side = (w + h) / 2;
        final cx = (minX + maxX) / 2;
        final cy = (minY + maxY) / 2;
        rect = Rect.fromCenter(center: Offset(cx, cy), width: side, height: side);
        label = 'Окружность';
      } else {
        rect = Rect.fromLTRB(minX, minY, maxX, maxY);
        label = 'Эллипс';
      }
      setState(() {
        s.kind = _ShapeKind.oval;
        s.ovalRect = rect;
        _snapToast = '✨ $label выровнен(а)';
      });
      return;
    }

    // 2) Проверка на прямую линию (с привязкой к горизонтали/вертикали/45°)
    if (directDist > 20 && totalLen / directDist < 1.16) {
      var endPt = p1;
      final dx = p1.dx - p0.dx;
      final dy = p1.dy - p0.dy;
      final angle = math.atan2(dy, dx);
      const snapAngles = [
        0.0,
        math.pi / 4,
        math.pi / 2,
        3 * math.pi / 4,
        math.pi,
        -math.pi / 4,
        -math.pi / 2,
        -3 * math.pi / 4,
        -math.pi,
      ];
      for (final target in snapAngles) {
        if ((angle - target).abs() < 0.12) {
          endPt = Offset(
            p0.dx + directDist * math.cos(target),
            p0.dy + directDist * math.sin(target),
          );
          break;
        }
      }
      setState(() {
        s.kind = _ShapeKind.line;
        s.points = [p0, endPt];
        _snapToast = '📏 Прямая выровнена';
      });
      return;
    }

    // 3) Сглаживание плавной кривой
    final smoothed = <Offset>[pts.first];
    final step = math.max(1, pts.length ~/ 18);
    for (int i = step; i < pts.length - step; i += step) {
      final avgX = (pts[i - 1].dx + pts[i].dx + pts[i + 1].dx) / 3;
      final avgY = (pts[i - 1].dy + pts[i].dy + pts[i + 1].dy) / 3;
      smoothed.add(Offset(avgX, avgY));
    }
    smoothed.add(pts.last);
    setState(() {
      s.kind = _ShapeKind.smooth;
      s.points = smoothed;
      _snapToast = '〰️ Кривая сглажена';
    });
  }

  void _openFullscreen() {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => Scaffold(
          appBar: AppBar(
            title: const Text('Черновик (удерживайте для выравнивания)'),
          ),
          body: const Padding(
            padding: EdgeInsets.all(8),
            child: SmartScratchpad(
              height: double.infinity,
              isFullscreen: true,
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      height: widget.isFullscreen ? null : widget.height,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFCBD5E1)),
      ),
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            decoration: const BoxDecoration(
              color: Color(0xFFF8FAFC),
              borderRadius: BorderRadius.vertical(top: Radius.circular(13)),
            ),
            child: Row(
              children: [
                ..._palette.map((c) => GestureDetector(
                      onTap: () => setState(() {
                        _color = c;
                        _eraser = false;
                      }),
                      child: Container(
                        margin: const EdgeInsets.symmetric(horizontal: 3),
                        width: 22,
                        height: 22,
                        decoration: BoxDecoration(
                          color: c,
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: !_eraser && _color == c
                                ? Colors.amber
                                : Colors.white,
                            width: !_eraser && _color == c ? 2.5 : 1,
                          ),
                        ),
                      ),
                    )),
                const SizedBox(width: 6),
                IconButton(
                  tooltip: 'Ластик',
                  iconSize: 19,
                  visualDensity: VisualDensity.compact,
                  color: _eraser ? Colors.blue : Colors.slateGrey,
                  icon: const Icon(Icons.cleaning_services_outlined),
                  onPressed: () => setState(() => _eraser = !_eraser),
                ),
                IconButton(
                  tooltip: 'Отменить',
                  iconSize: 19,
                  visualDensity: VisualDensity.compact,
                  icon: const Icon(Icons.undo),
                  onPressed: _strokes.isEmpty
                      ? null
                      : () => setState(() => _strokes.removeLast()),
                ),
                IconButton(
                  tooltip: 'Очистить',
                  iconSize: 19,
                  visualDensity: VisualDensity.compact,
                  icon: const Icon(Icons.delete_outline),
                  onPressed: _strokes.isEmpty
                      ? null
                      : () => setState(() {
                            _strokes.clear();
                            _snapToast = null;
                          }),
                ),
                const Spacer(),
                if (_snapToast != null)
                  Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: Text(
                      _snapToast!,
                      style: const TextStyle(
                        fontSize: 11,
                        color: Color(0xFF2563EB),
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                if (!widget.isFullscreen)
                  IconButton(
                    tooltip: 'На весь экран',
                    iconSize: 19,
                    visualDensity: VisualDensity.compact,
                    icon: const Icon(Icons.fullscreen),
                    onPressed: _openFullscreen,
                  ),
              ],
            ),
          ),
          Expanded(
            child: ClipRRect(
              borderRadius:
                  const BorderRadius.vertical(bottom: Radius.circular(13)),
              child: GestureDetector(
                onPanStart: (details) {
                  setState(() {
                    _snapToast = null;
                    _current = _Stroke(
                      points: [details.localPosition],
                      color: _eraser ? Colors.white : _color,
                      width: _eraser ? 16 : 2.6,
                      isEraser: _eraser,
                    );
                    _strokes.add(_current!);
                  });
                  _startHoldTimer();
                },
                onPanUpdate: (details) {
                  if (_current == null) return;
                  setState(() {
                    if (_current!.kind == _ShapeKind.freehand) {
                      _current!.points.add(details.localPosition);
                    }
                  });
                  _startHoldTimer();
                },
                onPanEnd: (_) {
                  _holdTimer?.cancel();
                  _current = null;
                },
                child: CustomPaint(
                  painter: _ScratchpadPainter(_strokes),
                  size: Size.infinite,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ScratchpadPainter extends CustomPainter {
  final List<_Stroke> strokes;
  _ScratchpadPainter(this.strokes);

  @override
  void paint(Canvas canvas, Size size) {
    // Клетка как в тетради
    final gridPaint = Paint()
      ..color = const Color(0xFFE2E8F0).withOpacity(0.55)
      ..strokeWidth = 0.7;
    const step = 22.0;
    for (double x = 0; x < size.width; x += step) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), gridPaint);
    }
    for (double y = 0; y < size.height; y += step) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), gridPaint);
    }

    for (final s in strokes) {
      final paint = Paint()
        ..color = s.color
        ..strokeWidth = s.width
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..style = PaintingStyle.stroke;

      if (s.kind == _ShapeKind.oval && s.ovalRect != null) {
        canvas.drawOval(s.ovalRect!, paint);
      } else if (s.kind == _ShapeKind.line && s.points.length >= 2) {
        canvas.drawLine(s.points.first, s.points.last, paint);
      } else if (s.points.length > 1) {
        final path = Path()..moveTo(s.points.first.dx, s.points.first.dy);
        if (s.kind == _ShapeKind.smooth && s.points.length >= 3) {
          for (int i = 1; i < s.points.length - 1; i++) {
            final mid = Offset(
              (s.points[i].dx + s.points[i + 1].dx) / 2,
              (s.points[i].dy + s.points[i + 1].dy) / 2,
            );
            path.quadraticBezierTo(
              s.points[i].dx,
              s.points[i].dy,
              mid.dx,
              mid.dy,
            );
          }
          path.lineTo(s.points.last.dx, s.points.last.dy);
        } else {
          for (int i = 1; i < s.points.length; i++) {
            path.lineTo(s.points[i].dx, s.points[i].dy);
          }
        }
        canvas.drawPath(path, paint);
      }
    }
  }

  @override
  bool shouldRepaint(covariant _ScratchpadPainter oldDelegate) => true;
}

extension _ColorFallback on Colors {
  static const Color slateGrey = Color(0xFF64748B);
}
