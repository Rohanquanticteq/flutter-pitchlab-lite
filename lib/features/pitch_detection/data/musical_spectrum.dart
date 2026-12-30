import 'dart:math' as math;
import 'dart:typed_data';

/// Overlapping Hann-window FFT, mapped to fractional chromatic pitch classes.
class MusicalSpectrum {
  static const size = 8192;
  static const hop = 1024;
  static const rows = 144;
  final _ring = Float64List(size);
  final _real = Float64List(size);
  final _imag = Float64List(size);
  final _window = Float64List.fromList(List.generate(size,
      (i) => 0.5 - 0.5 * math.cos(2 * math.pi * i / (size - 1))));
  int _write = 0;
  int _count = 0;

  void reset() {
    _write = 0;
    _count = 0;
    _ring.fillRange(0, size, 0);
  }

  void addFrame(Uint8List bytes, int sampleRate,
      void Function(Float32List) emit) {
    final data = ByteData.sublistView(bytes);
    for (var i = 0; i + 1 < bytes.length; i += 2) {
      _ring[_write] = data.getInt16(i, Endian.little) / 32768.0;
      _write = (_write + 1) % size;
      _count++;
      if (_count >= size && (_count - size) % hop == 0) {
        emit(_analyze(sampleRate));
      }
    }
  }

  Float32List _analyze(int sampleRate) {
    for (var i = 0, j = 0; i < size; i++) {
      _real[j] = _ring[(_write + i) % size] * _window[i];
      _imag[j] = 0;
      var bit = size >> 1;
      while (bit > 0 && (j & bit) != 0) {
        j ^= bit;
        bit >>= 1;
      }
      j ^= bit;
    }
    for (var length = 2; length <= size; length *= 2) {
      final half = length ~/ 2;
      for (var k = 0; k < half; k++) {
        final angle = -2 * math.pi * k / length;
        final c = math.cos(angle);
        final s = math.sin(angle);
        for (var i = k; i < size; i += length) {
          final j = i + half;
          final r = _real[j] * c - _imag[j] * s;
          final im = _real[j] * s + _imag[j] * c;
          _real[j] = _real[i] - r;
          _imag[j] = _imag[i] - im;
          _real[i] += r;
          _imag[i] += im;
        }
      }
    }
    final output = Float32List(rows);
    double magnitude(int k) =>
        math.sqrt(_real[k] * _real[k] + _imag[k] * _imag[k]) * 4 / size;
    final first = (65 * size / sampleRate).ceil();
    final last = (1800 * size / sampleRate).floor();
    for (var k = first; k <= last; k++) {
      final a = magnitude(k - 1);
      final b = magnitude(k);
      final c = magnitude(k + 1);
      if (b < a || b < c || b < 0.0015) continue;
      final denominator = a - 2 * b + c;
      final offset = denominator.abs() < 1e-12
          ? 0.0 : (0.5 * (a - c) / denominator).clamp(-0.5, 0.5).toDouble();
      final hz = (k + offset) * sampleRate / size;
      final midi = 69 + 12 * math.log(hz / 440) / math.ln2;
      final center = (midi % 12) * 12;
      final db = 20 * math.log(b) / math.ln10;
      final strength = ((db + 56) / 48).clamp(0.0, 1.0).toDouble();
      final spread = 1.2 + strength * 1.8;
      for (var d = -7; d <= 7; d++) {
        final row = (center.round() + d) % rows;
        final distance = center.round() + d - center;
        final energy = strength * math.exp(-distance * distance / (2 * spread * spread));
        if (energy > output[row]) output[row] = energy;
      }
    }
    return output;
  }
}
