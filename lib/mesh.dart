// Bluetooth LE mesh: every phone is BOTH a GATT server (peripheral) and a
// client (central). Messages are flooded to all neighbours, de-duplicated by
// id, and relayed with a decreasing TTL so they hop beyond direct range.
// Packets are split into small frames because one BLE write/notification
// only carries (MTU - 3) bytes.
//
// Connection arbitration: each Android phone puts a short tag (first 6 chars
// of its ID) in the advertisement. Only the phone with the LOWER tag dials;
// the other waits and gets the link through the notify subscription (_subs).
// This stops both phones connecting to each other at once (GATT error 133).
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';
import 'package:bluetooth_low_energy/bluetooth_low_energy.dart';
import 'package:flutter/foundation.dart';
import 'framing.dart';

final serviceUuid = UUID.fromString('f47b5e2d-4a9e-4c5a-9b3f-8b1e2a3c4d5e');
final charUuid = UUID.fromString('f47b5e2e-4a9e-4c5a-9b3f-8b1e2a3c4d5e');
const maxTtl = 7;
const peerTimeout = Duration(seconds: 45);
final _rng = Random.secure();
String newMsgId() => _rid(12);

String _rid(int n) =>
    List.generate(n, (_) => _rng.nextInt(16).toRadixString(16)).join();

// ---- Arbitration tag -------------------------------------------------------
const _mfgId = 0xFFFF; // reserved test company ID
const _tagLen = 6; // flags 3 + 128-bit UUID 18 + mfg (4 + 6) = 31 bytes (max)
const _dialFallback = Duration(seconds: 20); // dial anyway if they never do

Uint8List _tagOf(String id) => Uint8List.fromList(
  utf8.encode(id.padRight(_tagLen, '0').substring(0, _tagLen)),
);

int _cmpTag(Uint8List a, Uint8List b) {
  for (var i = 0; i < _tagLen; i++) {
    if (a[i] != b[i]) return a[i] - b[i];
  }
  return 0;
}

/// Thrown by Mesh.start() when Bluetooth cannot be used; [message] is shown to the person.
class BluetoothNotReady implements Exception {
  final String message;
  final bool needsSettings; // true -> offer "Open settings"
  BluetoothNotReady(this.message, {this.needsSettings = false});
  @override
  String toString() => message;
}

class NearbyAdvertisement {
  final String peripheralId;
  final String? name;
  final String? idPrefix;
  final int rssi;
  final DateTime lastSeen;

  const NearbyAdvertisement({
    required this.peripheralId,
    required this.name,
    required this.idPrefix,
    required this.rssi,
    required this.lastSeen,
  });
}

class Msg {
  // kind: 'm' message, 'h' hello, 'a' delivery acknowledgement (text = acked id)
  final String id, from, nick, text, kind;
  final String? to; // null = public broadcast
  final String? pub; // sender's public key (base64)
  final int ttl, ts;
  Msg({
    required this.id,
    required this.from,
    required this.nick,
    required this.text,
    this.kind = 'm',
    this.to,
    this.pub,
    this.ttl = maxTtl,
    int? ts,
  }) : ts = ts ?? DateTime.now().millisecondsSinceEpoch;
  Map<String, dynamic> toJson() => {
    'i': id,
    'f': from,
    'n': nick,
    't': text,
    'k': kind,
    'r': to,
    'p': pub,
    'l': ttl,
    's': ts,
  };
  factory Msg.fromJson(Map<String, dynamic> j) => Msg(
    id: j['i'],
    from: j['f'],
    nick: j['n'],
    text: j['t'],
    kind: j['k'],
    to: j['r'],
    pub: j['p'],
    ttl: j['l'],
    ts: j['s'],
  );
  Msg relayed() => Msg(
    id: id,
    from: from,
    nick: nick,
    text: text,
    kind: kind,
    to: to,
    pub: pub,
    ttl: ttl - 1,
    ts: ts,
  );
}

class Mesh {
  final central = CentralManager();
  final periph = PeripheralManager();
  final String myId;
  String nick;
  final String pubKey;
  Mesh(this.myId, this.nick, this.pubKey);

  late final Uint8List _myTag = _tagOf(myId);

  final _seen = <String>[]; // bounded de-dup window
  final _seenSet = <String>{};
  final _busy = <UUID>{};
  final _connectRetryAfter = <UUID, DateTime>{};
  final _firstSkipped = <UUID, DateTime>{}; // peers we let dial us
  final _links = <UUID, (Peripheral, GATTCharacteristic)>{}; // we are client
  final _subs = <UUID, Central>{}; // they subscribed to our server
  final _directPeerIds = <UUID, String>{};
  final _re = Reassembler();
  final _discovered = <UUID>{};
  late final GATTCharacteristic _char;
  Timer? _timer;
  bool advertising = false;
  bool discoveryActive = false;
  String lastError = '';

  final peers = <String, String>{}; // id -> nickname
  final peerKeys = <String, String>{}; // id -> public key (base64)
  final directPeers = <String, String>{}; // direct GATT peer id -> nickname
  final directPeerUuids = <String, UUID>{};
  final discoveredDevices = <UUID, NearbyAdvertisement>{};
  final _lastSeen = <String, DateTime>{};
  final messages = StreamController<Msg>.broadcast();
  final peerAvailable = StreamController<String>.broadcast();
  final changed = StreamController<void>.broadcast();

  int get links => _links.length + _subs.length;
  int get discovered => _discovered.length;

  /// Waits until Bluetooth is ON. Fails fast if the phone has no BLE or permission was refused.
  Future<void> _waitReady(BluetoothLowEnergyManager m) async {
    while (true) {
      switch (m.state) {
        case BluetoothLowEnergyState.poweredOn:
          return;
        case BluetoothLowEnergyState.unsupported:
          throw BluetoothNotReady(
            'This phone does not support Bluetooth Low Energy.',
          );
        case BluetoothLowEnergyState.unauthorized:
          throw BluetoothNotReady(
            'Bluetooth permission was denied.',
            needsSettings: true,
          );
        default: // unknown or powered off: wait for the next change (re-check every 2 s)
          await Future.any<Object?>([
            m.stateChanged.first,
            Future.delayed(const Duration(seconds: 2)),
          ]);
      }
    }
  }

  Future<void> start() async {
    await _waitReady(central); // BLE calls fail before the adapter is ready
    await _waitReady(periph);
    _char = GATTCharacteristic.mutable(
      uuid: charUuid,
      properties: [
        GATTCharacteristicProperty.write,
        GATTCharacteristicProperty.writeWithoutResponse,
        GATTCharacteristicProperty.notify,
      ],
      permissions: [GATTCharacteristicPermission.write],
      descriptors: [],
    );
    await periph.addService(
      GATTService(
        uuid: serviceUuid,
        isPrimary: true,
        includedServices: [],
        characteristics: [_char],
      ),
    );
    periph.characteristicWriteRequested.listen((e) async {
      try {
        await periph.respondWriteRequest(e.request);
      } catch (_) {}
      _onFrame(e.request.value, e.central.uuid);
    });
    periph.characteristicNotifyStateChanged.listen((e) {
      if (e.state) {
        _subs[e.central.uuid] = e.central;
      } else {
        _subs.remove(e.central.uuid);
        _forgetDirectPeer(e.central.uuid);
      }
      changed.add(null);
    });
    if (Platform.isAndroid) {
      periph.connectionStateChanged.listen((e) {
        if (e.state != ConnectionState.connected) {
          _subs.remove(e.central.uuid);
          _forgetDirectPeer(e.central.uuid);
          changed.add(null);
        }
      });
    }

    // iOS does not allow manufacturer data in adverts, so only Android sends the tag.
    try {
      await periph.startAdvertising(
        Advertisement(
          serviceUUIDs: [serviceUuid],
          manufacturerSpecificData:
              Platform.isAndroid
                  ? [ManufacturerSpecificData(id: _mfgId, data: _myTag)]
                  : [],
        ),
      );
      advertising = true;
    } catch (e) {
      advertising = false;
      lastError = 'Advertising failed: $e';
      changed.add(null);
    }

    central.discovered.listen(_onDiscovered);
    central.characteristicNotified.listen(
      (e) => _onFrame(e.value, e.peripheral.uuid),
    );
    central.connectionStateChanged.listen((e) {
      if (e.state == ConnectionState.disconnected) {
        _links.remove(e.peripheral.uuid);
        _busy.remove(e.peripheral.uuid);
        _forgetDirectPeer(e.peripheral.uuid);
        changed.add(null);
      }
    });
    try {
      // Android can omit 128-bit service UUIDs from the discovery record.
      // Discover broadly, then filter for AirLink adverts in _onDiscovered.
      await central.startDiscovery();
      discoveryActive = true;
    } catch (e) {
      discoveryActive = false;
      lastError = 'Discovery failed: $e';
      changed.add(null);
    }

    _hello();
    _timer = Timer.periodic(const Duration(seconds: 15), (_) {
      _hello();
      _prune();
    });
  }

  Future<void> stop() async {
    _timer?.cancel();
    advertising = false;
    discoveryActive = false;
    _discovered.clear();
    discoveredDevices.clear();
    directPeers.clear();
    directPeerUuids.clear();
    _directPeerIds.clear();
    try {
      await central.stopDiscovery();
    } catch (_) {}
    try {
      await periph.stopAdvertising();
    } catch (_) {}
  }

  /// Lower tag dials. Higher tag waits; if no link forms within [_dialFallback], it dials too.
  void _onDiscovered(DiscoveredEventArgs e) {
    final p = e.peripheral;
    var isAirLink = e.advertisement.serviceUUIDs.contains(serviceUuid);
    if (Platform.isAndroid) {
      isAirLink =
          isAirLink ||
          e.advertisement.manufacturerSpecificData.any(
            (m) => m.id == _mfgId && m.data.length == _tagLen,
          );
    }
    if (!isAirLink) return;

    _discovered.add(p.uuid);
    String? idPrefix;
    if (Platform.isAndroid) {
      for (final data in e.advertisement.manufacturerSpecificData) {
        if (data.id == _mfgId && data.data.length == _tagLen) {
          idPrefix = utf8.decode(data.data, allowMalformed: true);
        }
      }
    }
    String? name;
    try {
      name = e.advertisement.name;
    } on UnsupportedError {
      // Some platform implementations do not expose the advertising name.
    }
    discoveredDevices[p.uuid] = NearbyAdvertisement(
      peripheralId: p.uuid.toString(),
      name: name,
      idPrefix: idPrefix,
      rssi: e.rssi,
      lastSeen: DateTime.now(),
    );
    lastError = '';
    changed.add(null);
    if (_busy.contains(p.uuid) || _links.containsKey(p.uuid)) return;

    Uint8List? theirs;
    for (final m in e.advertisement.manufacturerSpecificData) {
      if (m.id == _mfgId && m.data.length == _tagLen) theirs = m.data;
    }

    if (theirs != null && _cmpTag(_myTag, theirs) > 0) {
      final first = _firstSkipped.putIfAbsent(p.uuid, DateTime.now);
      if (DateTime.now().difference(first) < _dialFallback) return;
      debugPrint('BLE: peer never dialled us, dialling it instead');
    }
    unawaited(_connect(p));
  }

  Future<void> _connect(Peripheral p) async {
    if (_busy.contains(p.uuid) || _links.containsKey(p.uuid)) return;
    final retryAfter = _connectRetryAfter[p.uuid];
    if (retryAfter != null && DateTime.now().isBefore(retryAfter)) return;
    _busy.add(p.uuid);
    var stage = 'connect';
    try {
      await central.connect(p).timeout(const Duration(seconds: 15));
      stage = 'discover GATT services';
      final services = await central
          .discoverGATT(p)
          .timeout(const Duration(seconds: 15));
      stage = 'find AirLink service and characteristic';
      final c = services
          .firstWhere((s) => s.uuid == serviceUuid)
          .characteristics
          .firstWhere((c) => c.uuid == charUuid);
      stage = 'enable notifications';
      await central
          .setCharacteristicNotifyState(p, c, state: true)
          .timeout(const Duration(seconds: 10));
      _links[p.uuid] = (p, c);
      _connectRetryAfter.remove(p.uuid);
      _firstSkipped.remove(p.uuid);
      debugPrint('BLE: linked to ${p.uuid}');
      changed.add(null);
      _hello();
    } catch (e) {
      debugPrint('BLE connection failed during $stage: $e');
      lastError = 'Link failed during $stage: $e';
      changed.add(null);
      // Random back-off so two phones don't keep retrying at the same instant.
      _connectRetryAfter[p.uuid] = DateTime.now().add(
        Duration(milliseconds: 2000 + _rng.nextInt(4000)),
      );
      try {
        await central.disconnect(p);
      } catch (_) {}
      _busy.remove(p.uuid);
    }
  }

  void _hello() => _flood(
    Msg(
      id: _rid(12),
      from: myId,
      nick: nick,
      text: '',
      kind: 'h',
      ttl: 3,
      pub: pubKey,
    ),
    local: false,
  );

  Future<bool> sendMsg(Msg m) {
    _markSeen(m.id);
    return _broadcast(m);
  }

  bool reaches(String id) => peers.containsKey(id);

  bool _markSeen(String id) {
    if (!_seenSet.add(id)) return false;
    _seen.add(id);
    if (_seen.length > 2000) _seenSet.remove(_seen.removeAt(0));
    return true;
  }

  void _flood(Msg m, {bool local = true}) {
    _markSeen(m.id);
    if (local && m.kind == 'm') messages.add(m);
    _broadcast(m);
  }

  Future<bool> _broadcast(Msg m) async {
    final data = utf8.encode(jsonEncode(m.toJson()));
    final fid = _rng.nextInt(1 << 32);
    var sent = false;
    for (final (p, c) in _links.values.toList()) {
      try {
        var max = 20; // safe default if the OS cannot tell us
        try {
          max = await central.getMaximumWriteLength(
            p,
            type: GATTCharacteristicWriteType.withResponse,
          );
        } catch (_) {}
        for (final f in splitFrames(data, fid, chunk: max - frameHeader)) {
          await central.writeCharacteristic(
            p,
            c,
            value: f,
            type: GATTCharacteristicWriteType.withResponse,
          );
        }
        sent = true;
      } catch (e) {
        debugPrint('BLE write failed: $e');
      }
    }
    for (final cen in _subs.values.toList()) {
      try {
        var max = 20;
        try {
          max = await periph.getMaximumNotifyLength(cen);
        } catch (_) {}
        for (final f in splitFrames(data, fid, chunk: max - frameHeader)) {
          await periph.notifyCharacteristic(cen, _char, value: f);
        }
        sent = true;
      } catch (e) {
        debugPrint('BLE notification failed: $e');
      }
    }
    return sent;
  }

  void _onFrame(Uint8List v, UUID source) {
    final whole = _re.add(v);
    if (whole != null) _onPacket(whole, source);
  }

  void _onPacket(Uint8List bytes, UUID source) {
    Msg m;
    try {
      m = Msg.fromJson(jsonDecode(utf8.decode(bytes)));
    } catch (_) {
      return;
    }
    if (m.from == myId) return;
    var becameDirectlyAvailable = false;
    if (m.kind == 'h' &&
        m.ttl == 3 &&
        (_links.containsKey(source) || _subs.containsKey(source))) {
      final previousId = _directPeerIds[source];
      if (previousId != null && previousId != m.from) _forgetDirectPeer(source);
      becameDirectlyAvailable = previousId != m.from;
      _directPeerIds[source] = m.from;
      directPeerUuids[m.from] = source;
      directPeers[m.from] = m.nick;
      changed.add(null);
    }
    if (!_markSeen(m.id)) return;
    final newlyAvailable =
        !_lastSeen.containsKey(m.from) || peers[m.from] != m.nick;
    _lastSeen[m.from] = DateTime.now();
    if (peers[m.from] != m.nick) {
      peers[m.from] = m.nick;
      changed.add(null);
    }
    if (m.pub != null && m.kind == 'h') peerKeys[m.from] = m.pub!;
    if (m.kind == 'h' && (becameDirectlyAvailable || newlyAvailable)) {
      peerAvailable.add(m.from);
    }
    if (m.kind != 'h' && (m.to == null || m.to == myId)) messages.add(m);
    if (m.ttl > 0) {
      // random delay so neighbours don't all relay at the same instant
      Future.delayed(
        Duration(milliseconds: 50 + _rng.nextInt(250)),
        () => _broadcast(m.relayed()),
      );
    }
  }

  void _prune() {
    final now = DateTime.now();
    _lastSeen.removeWhere((id, t) {
      final stale = now.difference(t) > peerTimeout;
      if (stale) {
        peers.remove(id);
        final sources =
            _directPeerIds.entries
                .where((entry) => entry.value == id)
                .map((entry) => entry.key)
                .toList();
        for (final source in sources) {
          _forgetDirectPeer(source);
        }
      }
      return stale;
    });
    discoveredDevices.removeWhere((uuid, device) {
      final stale = now.difference(device.lastSeen) > peerTimeout;
      if (stale) _discovered.remove(uuid);
      return stale;
    });
    // forget arbitration waits for peers no longer advertising
    _firstSkipped.removeWhere(
      (_, t) => now.difference(t) > const Duration(minutes: 2),
    );
    final cutoff = now.millisecondsSinceEpoch - 30000;
    _re.prune(cutoff); // drop incomplete messages
    changed.add(null);
  }

  void _forgetDirectPeer(UUID uuid) {
    final id = _directPeerIds.remove(uuid);
    if (id == null) return;
    UUID? replacement;
    for (final entry in _directPeerIds.entries) {
      if (entry.value == id) {
        replacement = entry.key;
        break;
      }
    }
    if (replacement == null) {
      directPeers.remove(id);
      directPeerUuids.remove(id);
    } else {
      directPeerUuids[id] = replacement;
    }
  }
}
