import 'dart:math' as math;
import 'dart:typed_data';
import 'package:flutter/material.dart';

class SpectrumColumn {
  SpectrumColumn(this.time, this.energy);
  final DateTime time;
  final Float32List energy;
}

/// Audio-energy display: each horizontal sample is a real FFT snapshot.
/// Frequency energy is folded into the 12 chromatic pitch classes.
class MusicalSpectrogramPainter extends CustomPainter {
  MusicalSpectrogramPainter({required this.columns, required this.now});
  final List<SpectrumColumn> columns;
  final DateTime now;
  static const notes = ['C', 'C#', 'D', 'D#', 'E', 'F', 'F#', 'G', 'G#', 'A', 'A#', 'B'];
  static const colors = [
    Color(0xFF9AEF62), Color(0xFF6EDB74), Color(0xFF62E8C4),
    Color(0xFF74D4DB), Color(0xFF81C9F2), Color(0xFF787BF2),
    Color(0xFF7974D5), Color(0xFFC152E9), Color(0xFFD950B4),
    Color(0xFFF26772), Color(0xFFF29B68), Color(0xFFD5C766),
  ];

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawColor(Colors.black, BlendMode.src);
    if (size.width < 65 || size.height < 70) return;
    const left = 52.0;
    const pad = 24.0;
    final bottom = size.height - pad;
    final step = (size.height - pad * 2) / 11;
    final guide = Paint()..color = const Color(0xFF7D858A).withValues(alpha: .42)
      ..strokeWidth = 1.1;
    for (var i = 0; i < 12; i++) {
      final y = bottom - i * step;
      canvas.drawLine(Offset(left, y), Offset(size.width, y), guide);
      final label = TextPainter(
        text: TextSpan(text: notes[i],
          style: const TextStyle(color: Color(0xFFE9EAEC), fontSize: 24,
            fontWeight: FontWeight.w300)),
        textDirection: TextDirection.ltr,
      )..layout();
      label.paint(canvas, Offset(8, y - label.height / 2));
    }
    final width = size.width - left - 16;
    const durationMicros = 8000000.0;
    for (final column in columns) {
      final age = now.difference(column.time).inMicroseconds.toDouble();
      if (age < 0 || age > durationMicros) continue;
      final x = size.width - 8 - age / durationMicros * width;
      for (var i = 0; i < column.energy.length; i++) {
        final v = column.energy[i];
        if (v < 0.075) continue;
        final note = i ~/ 12;
        final y = bottom - (i / 12) * step;
        if (y < pad || y > bottom) continue;
        final fade = 1 - age / durationMicros * 0.20;
        final intensity = math.pow(v, 1.25).toDouble() * fade;
        final color = colors[note % 12];
        canvas.drawLine(Offset(x, y - step / 32), Offset(x, y + step / 32),
          Paint()..color = color.withValues(alpha: (intensity * .62).clamp(0.0, .95))
            ..strokeWidth = 1.0 + intensity * 2.5
            ..strokeCap = StrokeCap.round);
      }
    }
  }

  @override
  bool shouldRepaint(covariant MusicalSpectrogramPainter oldDelegate) => true;
}
