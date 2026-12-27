import 'dart:math';
import 'dart:typed_data';
import 'package:flutter_test/flutter_test.dart';
import 'package:air_link_chat/framing.dart';

Uint8List _data(int n) => Uint8List.fromList(List.generate(n, (i) => (i * 7 + 3) % 256));

void main() {
  test('splits and reassembles in order for many sizes', () {
    for (final n in [1, 149, 150, 151, 300, 450, 1000, 5000]) {
      final d = _data(n), r = Reassembler();
      Uint8List? out;
      for (final f in splitFrames(d, 42)) {
        out = r.add(f);
      }
      expect(out, d, reason: 'size $n');
    }
  });

  test('reassembles out-of-order frames with duplicates', () {
    final d = _data(1000), r = Reassembler();
    final frames = splitFrames(d, 7)..shuffle(Random(1));
    Uint8List? out;
    for (final f in [...frames, ...frames]) {
      out ??= r.add(f);
    }
    expect(out, d);
  });

  test('keeps two interleaved messages separate', () {
    final a = _data(400), b = _data(333).reversed.toList(), r = Reassembler();
    final fa = splitFrames(a, 1), fb = splitFrames(b, 2);
    final got = <Uint8List>[];
    for (var i = 0; i < 3; i++) {
      for (final f in [fa[i], if (i < fb.length) fb[i]]) {
        final o = r.add(f);
        if (o != null) got.add(o);
      }
    }
    expect(got.length, 2);
    expect(got.any((x) => x.length == 400), true);
    expect(got.any((x) => x.length == 333), true);
  });

  test('ignores garbage and prunes incomplete messages', () {
    final r = Reassembler();
    expect(r.add(Uint8List.fromList([1, 2, 3])), isNull);
    final f = splitFrames(_data(400), 9);
    r.add(f.first, nowMs: 1000);
    expect(r.pending, 1);
    r.prune(2000);
    expect(r.pending, 0);
  });

  test('respects a smaller per-connection chunk size', () {
    final d = _data(300), r = Reassembler();
    final frames = splitFrames(d, 5, chunk: 14); // e.g. default 23-byte MTU: 20 - 6
    expect(frames.every((f) => f.length <= 20), true);
    Uint8List? out;
    for (final f in frames) { out = r.add(f); }
    expect(out, d);
  });

  test('uses extended frame headers for payloads above 255 frames', () {
    final d = _data(150 * 256), r = Reassembler();
    final frames = splitFrames(d, 1);
    expect(frames.length, greaterThan(255));
    Uint8List? out;
    for (final f in frames) { out = r.add(f); }
    expect(out, d);
  });

  test('rejects payloads above the extended frame limit', () {
    expect(() => splitFrames(_data(10 * 8193), 1, chunk: 14),
        throwsArgumentError);
  });
}
