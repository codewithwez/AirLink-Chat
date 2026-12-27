// Splits a packet into small BLE frames and puts them back together.
// Large frames use a zero count followed by 2-byte index and count fields;
// older clients ignore them while legacy-sized frames remain unchanged.
import 'dart:math';
import 'dart:typed_data';

const chunkSize = 150; // largest payload per frame we ever use
const frameHeader = 6; // 4-byte frame id + index + count
const _extendedFrameHeader = 10;
const _maxFrameCount = 8192;

/// [chunk] = payload bytes per frame; pass (maxWriteLength - frameHeader) for the connection in use.
List<Uint8List> splitFrames(List<int> data, int frameId, {int chunk = chunkSize}) {
  final connectionChunk = min(max(chunk, 8), chunkSize);
  var size = connectionChunk;
  var count = max(1, (data.length / size).ceil());
  final extended = count > 255;
  if (extended) {
    size = max(connectionChunk - (_extendedFrameHeader - frameHeader), 8);
    if (size + _extendedFrameHeader > connectionChunk + frameHeader) {
      throw ArgumentError('connection frame size is too small for large messages');
    }
    count = max(1, (data.length / size).ceil());
  }
  if (count > _maxFrameCount) throw ArgumentError('message too large');
  return List.generate(count, (i) {
    final part = data.sublist(min(i * size, data.length), min((i + 1) * size, data.length));
    final b = BytesBuilder()
      ..add((ByteData(4)..setUint32(0, frameId)).buffer.asUint8List())
      ..addByte(i & 0xff)
      ..addByte(extended ? 0 : count);
    if (extended) {
      b.add((ByteData(4)
            ..setUint16(0, i)
            ..setUint16(2, count))
          .buffer
          .asUint8List());
    }
    b.add(part);
    return b.toBytes();
  });
}

class _Partial {
  final int time;
  final List<Uint8List?> chunks;
  _Partial(this.time, int n) : chunks = List<Uint8List?>.filled(n, null);
}

class Reassembler {
  final _partial = <int, _Partial>{};
  int get pending => _partial.length;

  /// Feed one received frame; returns the whole payload when the last frame arrives.
  Uint8List? add(Uint8List v, {int? nowMs}) {
    if (v.length < 7) return null;
    final fid = ByteData.sublistView(v, 0, 4).getUint32(0);
    late final int idx, count, payloadOffset;
    if (v[5] == 0) {
      if (v.length < _extendedFrameHeader + 1) return null;
      final extended = ByteData.sublistView(v, 6, _extendedFrameHeader);
      idx = extended.getUint16(0);
      count = extended.getUint16(2);
      payloadOffset = _extendedFrameHeader;
      if (count <= 255) return null;
    } else {
      idx = v[4];
      count = v[5];
      payloadOffset = frameHeader;
    }
    if (count == 0 || count > _maxFrameCount || idx >= count) return null;
    final p = _partial.putIfAbsent(
        fid, () => _Partial(nowMs ?? DateTime.now().millisecondsSinceEpoch, count));
    if (p.chunks.length != count) return null;
    p.chunks[idx] = v.sublist(payloadOffset);
    if (p.chunks.any((c) => c == null)) return null;
    _partial.remove(fid);
    return Uint8List.fromList(p.chunks.expand((c) => c!).toList());
  }

  void prune(int cutoffMs) => _partial.removeWhere((_, p) => p.time < cutoffMs);
}
