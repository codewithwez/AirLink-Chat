import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';
import 'package:audioplayers/audioplayers.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:record/record.dart';
import 'package:wakelock_plus/wakelock_plus.dart';
import 'firebase_options.dart';
import 'hub.dart';
import 'mesh.dart';
import 'voice_note.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const AirLinkApp());
}

class AirLinkApp extends StatefulWidget {
  const AirLinkApp({super.key});

  @override
  State<AirLinkApp> createState() => _AirLinkAppState();
}

class _AirLinkAppState extends State<AirLinkApp> {
  late final Future<void> _firebaseInitialization;

  @override
  void initState() {
    super.initState();
    _firebaseInitialization = _initializeFirebase();
  }

  Future<void> _initializeFirebase() async {
    try {
      await Firebase.initializeApp(
        options: DefaultFirebaseOptions.currentPlatform,
      );
    } catch (_) {} // not configured -> Bluetooth-only mode
  }

  @override
  Widget build(BuildContext context) {
    final accent = Colors.greenAccent.shade400;
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'AirLink Chat',
      theme: ThemeData.dark().copyWith(
        scaffoldBackgroundColor: Colors.black,
        colorScheme: ColorScheme.fromSeed(
          seedColor: accent,
          brightness: Brightness.dark,
        ).copyWith(
          primary: accent,
          secondary: accent,
          surface: Colors.black,
          onSurface: Colors.white,
        ),
        dialogTheme: DialogThemeData(
          backgroundColor: Colors.black,
          titleTextStyle: const TextStyle(
            color: Colors.white,
            fontSize: 20,
            fontWeight: FontWeight.w500,
          ),
          contentTextStyle: TextStyle(color: Colors.grey.shade300),
        ),
        bottomSheetTheme: const BottomSheetThemeData(
          backgroundColor: Colors.black,
          modalBackgroundColor: Colors.black,
        ),
        popupMenuTheme: PopupMenuThemeData(
          color: Colors.grey.shade900,
          textStyle: const TextStyle(color: Colors.white),
        ),
        snackBarTheme: SnackBarThemeData(
          backgroundColor: Colors.grey.shade900,
          contentTextStyle: const TextStyle(color: Colors.white),
          actionTextColor: accent,
        ),
        textButtonTheme: TextButtonThemeData(
          style: TextButton.styleFrom(foregroundColor: accent),
        ),
        inputDecorationTheme: InputDecorationTheme(
          filled: true,
          fillColor: Colors.grey.shade900,
          hintStyle: TextStyle(color: Colors.grey.shade500),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(10),
            borderSide: BorderSide(color: Colors.grey.shade700),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(10),
            borderSide: BorderSide(color: accent),
          ),
        ),
      ),
      home: FutureBuilder<void>(
        future: _firebaseInitialization,
        builder:
            (context, snapshot) =>
                snapshot.connectionState == ConnectionState.done
                    ? const ChatPage()
                    : const LoadingScreen(),
      ),
    );
  }
}

class LoadingScreen extends StatelessWidget {
  const LoadingScreen({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: const Color(0xFF0D1119),
    body: Stack(
      fit: StackFit.expand,
      children: [
        Image.asset(
          'assets/branding/airlink_loading_screen.png',
          fit: BoxFit.cover,
        ),
        Align(
          alignment: Alignment.bottomCenter,
          child: SafeArea(
            child: Padding(
              padding: const EdgeInsets.only(bottom: 28),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  SizedBox(
                    width: 22,
                    height: 22,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: Colors.greenAccent.shade400,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'Starting AirLink Chat',
                    style: TextStyle(
                      color: Colors.grey.shade400,
                      fontSize: 12,
                      letterSpacing: 1.2,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    ),
  );
}

class _FeatureInfoTile extends StatelessWidget {
  const _FeatureInfoTile({
    required this.icon,
    required this.title,
    required this.description,
  });

  final IconData icon;
  final String title;
  final String description;

  @override
  Widget build(BuildContext context) => ListTile(
    contentPadding: const EdgeInsets.symmetric(vertical: 2),
    leading: Icon(icon, color: Colors.greenAccent.shade400),
    title: Text(
      title,
      style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600),
    ),
    subtitle: Text(
      description,
      style: TextStyle(color: Colors.grey.shade400, height: 1.35),
    ),
  );
}

class WelcomePage extends StatelessWidget {
  const WelcomePage({super.key});

  @override
  Widget build(BuildContext context) {
    const background = Colors.black;
    final accent = Colors.greenAccent.shade400;
    return Scaffold(
      backgroundColor: background,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 32),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 440),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 128,
                    height: 128,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: Colors.grey.shade900,
                      border: Border.all(color: accent.withValues(alpha: 0.35)),
                      boxShadow: [
                        BoxShadow(
                          color: accent.withValues(alpha: 0.12),
                          blurRadius: 36,
                          spreadRadius: 4,
                        ),
                      ],
                    ),
                    child: Stack(
                      alignment: Alignment.center,
                      children: [
                        Icon(
                          Icons.wifi_tethering_rounded,
                          size: 72,
                          color: accent,
                        ),
                        Positioned(
                          right: 22,
                          bottom: 23,
                          child: Container(
                            padding: const EdgeInsets.all(4),
                            decoration: BoxDecoration(
                              color: Colors.grey.shade900,
                              shape: BoxShape.circle,
                            ),
                            child: const Icon(
                              Icons.chat_bubble_rounded,
                              size: 27,
                              color: Colors.white,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 32),
                  const Text(
                    'AirLink Chat',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 32,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.3,
                    ),
                  ),
                  const SizedBox(height: 14),
                  const Text(
                    'Stay connected, wherever you are.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: Colors.grey,
                      fontSize: 19,
                      height: 1.4,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'Send messages nearby over Bluetooth or reach friends farther away with internet.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: Colors.grey.shade400,
                      fontSize: 15,
                      height: 1.6,
                    ),
                  ),
                  const SizedBox(height: 36),
                  SizedBox(
                    width: double.infinity,
                    height: 56,
                    child: FilledButton.icon(
                      onPressed: () {
                        Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) => const ChatPage(),
                          ),
                        );
                      },
                      style: FilledButton.styleFrom(
                        backgroundColor: accent,
                        foregroundColor: background,
                        textStyle: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                        ),
                      ),
                      icon: const Icon(Icons.arrow_forward_rounded),
                      label: const Text('Start chatting'),
                    ),
                  ),
                  const SizedBox(height: 22),
                  Text(
                    'Private conversations. No network required nearby.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: Colors.grey.shade600, fontSize: 12),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class ChatPage extends StatefulWidget {
  const ChatPage({super.key});
  @override
  State<ChatPage> createState() => _ChatPageState();
}

class _ChatPageState extends State<ChatPage> {
  final hub = Hub();
  final input = TextEditingController();
  final searchInput = TextEditingController();
  final scroll = ScrollController();
  final recorder = AudioRecorder();
  final player = AudioPlayer();
  late final StreamSubscription<void> _playbackComplete;
  Timer? _recordTimer;
  String? _recordPath, _playingVoiceId;
  DateTime? _recordStarted;
  Uint8List? _pendingVoice;
  int _recordingSeconds = 0;
  List<Map<String, Object?>> rows = [];
  List<Map<String, Object?>> conversations = [];
  List<Map<String, Object?>> contacts = [];
  Map<String, int> unread = {};
  int pendingCount = 0;
  int selectedTab = 0;
  String chat = '*', chatName = 'public', status = 'Starting…';
  bool up = false, denied = false, recording = false;
  bool viewingThread = false, queuedOnly = false;
  bool _stoppingRecording = false, sendingVoice = false;

  @override
  void initState() {
    super.initState();
    _playbackComplete = player.onPlayerComplete.listen((_) {
      if (mounted) setState(() => _playingVoiceId = null);
    });
    _init();
  }

  Future<void> _init() async {
    try {
      await hub.init();
    } catch (e) {
      if (!mounted) return;
      setState(() => status = 'Could not initialize local chat');
      _showNotice(
        'Could not initialize local chat: $e',
        icon: Icons.error_outline_rounded,
        color: Colors.redAccent,
        duration: const Duration(seconds: 6),
      );
      return;
    }
    if (!mounted) return;
    hub.updates.stream.listen((_) {
      unawaited(
        _reload().catchError((Object e) {
          _showNotice(
            'Could not refresh chats: $e',
            icon: Icons.error_outline_rounded,
            color: Colors.redAccent,
          );
        }),
      );
    });
    hub.incoming.stream.listen((r) {
      if (mounted && (!viewingThread || r['peer'] != chat)) {
        final peer = r['peer'] as String? ?? '*';
        final nick = r['nick'] as String? ?? 'Someone';
        _showNotice(
          'New ${peer == '*' ? 'public' : 'private'} message from $nick',
          icon: Icons.mark_chat_unread_rounded,
          color: Colors.lightGreenAccent,
          duration: const Duration(seconds: 5),
          replaceCurrent: false,
          action: SnackBarAction(
            label: 'OPEN',
            onPressed: () => _openThread(peer, peer == '*' ? 'Everyone' : nick),
          ),
        );
      }
    });
    setState(() => up = true);
    try {
      await _reload();
    } catch (e) {
      _showNotice(
        'Could not load local chats: $e',
        icon: Icons.error_outline_rounded,
        color: Colors.redAccent,
      );
    }
    hub.startLoops(); // Firebase + retry loop runs independently of Bluetooth
    try {
      await WakelockPlus.enable();
    } catch (_) {} // keep screen on while chatting
    if (!mounted) return;
    setState(() => status = 'Waiting for Bluetooth to be ON…');
    if (Platform.isAndroid) {
      final permissionStatuses =
          await [
            Permission.bluetoothScan,
            Permission.bluetoothConnect,
            Permission.bluetoothAdvertise,
            Permission.locationWhenInUse,
          ].request();
      if (!mounted) return;
      final permissionsGranted =
          permissionStatuses[Permission.bluetoothScan]?.isGranted == true &&
          permissionStatuses[Permission.bluetoothConnect]?.isGranted == true &&
          permissionStatuses[Permission.bluetoothAdvertise]?.isGranted == true;
      if (!permissionsGranted) {
        setState(() {
          status = 'Bluetooth permission denied';
          denied = true;
        });
        _showNotice(
          'Bluetooth permissions are needed to find nearby peers.',
          icon: Icons.bluetooth_disabled_rounded,
          color: Colors.orangeAccent,
          action: SnackBarAction(
            label: 'SETTINGS',
            onPressed: () => hub.mesh.central.showAppSettings(),
          ),
        );
        return;
      }
    }
    // iOS: CoreBluetooth shows its own permission dialog the first time Bluetooth is used.
    try {
      await hub.startMesh();
      if (!mounted) return;
      setState(() => status = 'Mesh online');
    } on BluetoothNotReady catch (e) {
      if (!mounted) return;
      setState(() {
        status = e.message;
        denied = e.needsSettings;
      });
      _showNotice(
        e.message,
        icon: Icons.bluetooth_disabled_rounded,
        color: Colors.orangeAccent,
        action:
            e.needsSettings
                ? SnackBarAction(
                  label: 'SETTINGS',
                  onPressed: () => hub.mesh.central.showAppSettings(),
                )
                : null,
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => status = 'Bluetooth error: $e');
      _showNotice(
        'Bluetooth could not start: $e',
        icon: Icons.error_outline_rounded,
        color: Colors.redAccent,
        duration: const Duration(seconds: 6),
      );
    }
  }

  void _showNotice(
    String message, {
    IconData icon = Icons.info_outline_rounded,
    Color? color,
    Duration duration = const Duration(seconds: 4),
    SnackBarAction? action,
    bool replaceCurrent = true,
  }) {
    if (!mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    if (replaceCurrent) messenger.hideCurrentSnackBar();
    messenger.showSnackBar(
      SnackBar(
        behavior: SnackBarBehavior.floating,
        duration: duration,
        backgroundColor: const Color(0xFF202631),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        content: Row(
          children: [
            Icon(icon, color: color ?? Colors.greenAccent.shade400, size: 19),
            const SizedBox(width: 10),
            Expanded(child: Text(message)),
          ],
        ),
        action: action,
      ),
    );
  }

  Future<void> _copyMyId() async {
    try {
      await Clipboard.setData(ClipboardData(text: hub.myId));
      _showNotice('AirLink ID copied.', icon: Icons.copy_rounded);
    } catch (e) {
      _showNotice(
        'Could not copy AirLink ID: $e',
        icon: Icons.error_outline_rounded,
        color: Colors.redAccent,
      );
    }
  }

  Future<void> _reload() async {
    final r =
        viewingThread ? await hub.store.chat(chat) : <Map<String, Object?>>[];
    if (viewingThread) await hub.store.markRead(chat);
    final u = await hub.store.unread();
    final threads = await hub.store.conversations();
    final savedContacts = await hub.store.peers();
    final queued = await hub.store.pendingCount();
    if (!mounted) return;
    setState(() {
      rows = r;
      unread = u;
      conversations = threads;
      contacts = savedContacts;
      pendingCount = queued;
    });
    if (viewingThread) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (scroll.hasClients) scroll.jumpTo(scroll.position.maxScrollExtent);
      });
    }
  }

  void _openThread(String peer, String name) {
    setState(() {
      chat = peer;
      chatName = name;
      viewingThread = true;
    });
    _reload();
  }

  void _closeThread() {
    setState(() => viewingThread = false);
    _reload();
  }

  void _selectTab(int index) {
    setState(() {
      selectedTab = index;
      viewingThread = false;
    });
    _reload();
  }

  Future<void> _send() async {
    final t = input.text.trim();
    if (t.isEmpty) return;
    input.clear();
    final text = t.length > 200 ? t.substring(0, 200) : t;
    final peer = chat;
    try {
      if (peer == '*') {
        await hub.sendPublic(text);
      } else {
        final error = await hub.sendPrivate(peer, text);
        if (error != null) {
          if (mounted) {
            input.value = TextEditingValue(
              text: t,
              selection: TextSelection.collapsed(offset: t.length),
            );
            _showNotice(
              error,
              icon: Icons.error_outline_rounded,
              color: Colors.orangeAccent,
            );
          }
          return;
        }
      }
      if (!mounted) return;
      await _reload();
      await _showQueuedMessageNotice(peer);
    } catch (e) {
      _showNotice(
        'Could not send message: $e. Check the conversation before retrying.',
        icon: Icons.error_outline_rounded,
        color: Colors.redAccent,
        duration: const Duration(seconds: 6),
      );
    }
  }

  Future<void> _showQueuedMessageNotice(String peer) async {
    final messages = await hub.store.chat(peer);
    if (!mounted || messages.isEmpty) return;
    final latest = messages.last;
    if (latest['mine'] != 1 || latest['status'] != 'pending') return;
    _showNotice(
      'Saved on this device; waiting for a nearby peer or internet.',
      icon: Icons.schedule_rounded,
      color: Colors.orangeAccent,
      duration: const Duration(seconds: 6),
      action: SnackBarAction(label: 'QUEUE', onPressed: _viewQueuedMessages),
    );
  }

  void _viewQueuedMessages() {
    setState(() {
      selectedTab = 0;
      viewingThread = false;
      queuedOnly = true;
    });
    _reload();
  }

  Future<void> _toggleRecording() async {
    if (recording) {
      await _stopRecording();
      return;
    }
    if (sendingVoice || _pendingVoice != null) return;
    try {
      if (!await recorder.hasPermission()) {
        _showNotice(
          'Microphone permission is required to record.',
          icon: Icons.mic_off_outlined,
          color: Colors.orangeAccent,
          action: SnackBarAction(
            label: 'SETTINGS',
            onPressed: () => openAppSettings(),
          ),
        );
        return;
      }
      final directory = await getTemporaryDirectory();
      final path = p.join(
        directory.path,
        'airlink_${DateTime.now().microsecondsSinceEpoch}.m4a',
      );
      await player.stop();
      if (mounted) setState(() => _playingVoiceId = null);
      await recorder.start(
        const RecordConfig(
          encoder: AudioEncoder.aacLc,
          bitRate: 12000,
          sampleRate: 16000,
          numChannels: 1,
          autoGain: true,
          echoCancel: true,
          noiseSuppress: true,
        ),
        path: path,
      );
      if (!mounted) {
        await recorder.cancel();
        return;
      }
      setState(() {
        recording = true;
        _recordPath = path;
        _recordStarted = DateTime.now();
        _recordingSeconds = 0;
      });
      _recordTimer = Timer.periodic(const Duration(seconds: 1), (_) {
        if (!mounted || _recordStarted == null) return;
        final elapsed = DateTime.now().difference(_recordStarted!);
        if (elapsed >= maxVoiceNoteDuration) {
          unawaited(_stopRecording());
        } else {
          setState(() => _recordingSeconds = elapsed.inSeconds);
        }
      });
    } catch (e) {
      _showNotice(
        'Could not start recording: $e',
        icon: Icons.error_outline_rounded,
        color: Colors.redAccent,
      );
    }
  }

  Future<void> _stopRecording() async {
    if (!recording || _stoppingRecording) return;
    _stoppingRecording = true;
    _recordTimer?.cancel();
    final path = _recordPath;
    try {
      final recordedPath = await recorder.stop();
      final filePath = recordedPath ?? path;
      if (filePath == null) return;
      final file = File(filePath);
      final bytes = await file.readAsBytes();
      if (await file.exists()) await file.delete();
      if (!mounted) return;
      if (bytes.isEmpty || bytes.length > maxVoiceNoteBytes) {
        _showNotice(
          bytes.isEmpty
              ? 'No audio was recorded.'
              : 'Voice note is too large. Keep it under ${maxVoiceNoteBytes ~/ 1024} KB.',
          icon: Icons.warning_amber_rounded,
          color: Colors.orangeAccent,
        );
      } else {
        setState(() => _pendingVoice = Uint8List.fromList(bytes));
      }
    } catch (e) {
      _showNotice(
        'Could not finish recording: $e',
        icon: Icons.error_outline_rounded,
        color: Colors.redAccent,
      );
    } finally {
      _stoppingRecording = false;
      if (mounted) {
        setState(() {
          recording = false;
          _recordPath = null;
          _recordStarted = null;
          _recordingSeconds = 0;
        });
      }
    }
  }

  Future<void> _discardRecording() async {
    _recordTimer?.cancel();
    final path = _recordPath;
    try {
      if (recording) await recorder.cancel();
      if (path != null) {
        final file = File(path);
        if (await file.exists()) await file.delete();
      }
    } catch (e) {
      _showNotice(
        'Could not discard recording: $e',
        icon: Icons.error_outline_rounded,
        color: Colors.redAccent,
      );
    } finally {
      if (mounted) {
        setState(() {
          recording = false;
          _recordPath = null;
          _recordStarted = null;
          _recordingSeconds = 0;
          _pendingVoice = null;
        });
      }
    }
  }

  Future<void> _sendVoiceNote() async {
    final bytes = _pendingVoice;
    if (bytes == null || sendingVoice) return;
    setState(() => sendingVoice = true);
    String? error;
    try {
      error =
          chat == '*'
              ? await hub.sendPublicVoice(bytes)
              : await hub.sendPrivateVoice(chat, bytes);
    } catch (e) {
      error = 'Could not send voice note: $e';
    }
    if (!mounted) return;
    setState(() {
      sendingVoice = false;
      if (error == null) _pendingVoice = null;
    });
    if (error != null) {
      _showNotice(
        error,
        icon: Icons.error_outline_rounded,
        color: Colors.redAccent,
      );
    } else {
      await _reload();
      await _showQueuedMessageNotice(chat);
    }
  }

  Future<void> _toggleVoicePlayback(String id, String text) async {
    final bytes = decodeVoiceNote(text);
    if (bytes == null) {
      _showNotice(
        'This voice note cannot be played.',
        icon: Icons.warning_amber_rounded,
        color: Colors.orangeAccent,
      );
      return;
    }
    try {
      if (_playingVoiceId == id && player.state == PlayerState.playing) {
        await player.pause();
        if (mounted) setState(() {});
        return;
      }
      if (_playingVoiceId == id && player.state == PlayerState.paused) {
        await player.resume();
        if (mounted) setState(() {});
        return;
      }
      await player.stop();
      setState(() => _playingVoiceId = id);
      await player.play(BytesSource(bytes, mimeType: 'audio/mp4'));
    } catch (e) {
      if (mounted) {
        setState(() => _playingVoiceId = null);
        _showNotice(
          'Could not play voice note: $e',
          icon: Icons.error_outline_rounded,
          color: Colors.redAccent,
        );
      }
    }
  }

  Future<String?> _ask(String title, {String? initial, int? max}) {
    final c = TextEditingController(text: initial);
    return showDialog<String>(
      context: context,
      builder:
          (_) => AlertDialog(
            title: Text(title),
            content: TextField(controller: c, maxLength: max),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context, c.text),
                child: const Text('OK'),
              ),
            ],
          ),
    );
  }

  Future<bool> _confirm(String msg) async =>
      await showDialog<bool>(
        context: context,
        builder:
            (_) => AlertDialog(
              content: Text(msg),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(context, false),
                  child: const Text('Cancel'),
                ),
                TextButton(
                  onPressed: () => Navigator.pop(context, true),
                  child: const Text('Yes'),
                ),
              ],
            ),
      ) ??
      false;

  Future<void> _menu(String v) async {
    if (v == 'info') {
      await _showInfo();
    } else if (v == 'nick') {
      final n = await _ask('Your nickname', initial: hub.nick, max: 20);
      if (!mounted || n == null || n.trim().isEmpty) return;
      try {
        await hub.setNick(n.trim());
        if (!mounted) return;
        setState(() {});
        await _reload();
        _showNotice(
          'Nickname updated.',
          icon: Icons.check_circle_outline_rounded,
        );
      } catch (e) {
        _showNotice(
          'Could not update nickname: $e',
          icon: Icons.error_outline_rounded,
          color: Colors.redAccent,
        );
      }
    } else if (v == 'clear') {
      if (!await _confirm(
        'Delete all messages in "$chatName" from this phone?',
      )) {
        return;
      }
      try {
        await hub.clearChat(chat);
        if (!mounted) return;
        await _reload();
        _showNotice(
          'Chat history cleared on this device.',
          icon: Icons.delete_sweep_outlined,
        );
      } catch (e) {
        _showNotice(
          'Could not clear this chat: $e',
          icon: Icons.error_outline_rounded,
          color: Colors.redAccent,
        );
      }
    } else if (v == 'wipe') {
      if (!await _confirm(
        'Delete ALL messages, contacts and your identity key? '
        'You will get a new ID and the app will close.',
      )) {
        return;
      }
      try {
        await hub.wipe();
        await SystemNavigator.pop();
      } catch (e) {
        _showNotice(
          'Could not wipe app data: $e',
          icon: Icons.error_outline_rounded,
          color: Colors.redAccent,
        );
      }
    }
  }

  Future<void> _showInfo() => showDialog<void>(
    context: context,
    builder:
        (dialogContext) => AlertDialog(
          backgroundColor: Colors.black,
          surfaceTintColor: Colors.black,
          titleTextStyle: const TextStyle(
            color: Colors.white,
            fontSize: 20,
            fontWeight: FontWeight.w500,
          ),
          contentTextStyle: TextStyle(color: Colors.grey.shade300),
          title: Row(
            children: [
              Icon(Icons.info_outline, color: Colors.greenAccent.shade400),
              const SizedBox(width: 10),
              const Text('AirLink Chat features'),
            ],
          ),
          content: SizedBox(
            width: 420,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: const [
                  _FeatureInfoTile(
                    icon: Icons.bluetooth_searching,
                    title: 'Offline Bluetooth mesh',
                    description:
                        'Chat with nearby phones without needing internet.',
                  ),
                  _FeatureInfoTile(
                    icon: Icons.lock_outline,
                    title: 'Private chats',
                    description:
                        'Private messages are end-to-end encrypted and can use Firebase when a contact is out of Bluetooth range.',
                  ),
                  _FeatureInfoTile(
                    icon: Icons.public,
                    title: 'Public nearby chat',
                    description:
                        'Send messages to nearby people over Bluetooth. Public messages are not encrypted.',
                  ),
                  _FeatureInfoTile(
                    icon: Icons.mic_none,
                    title: 'Voice notes',
                    description:
                        'Record and play notes up to 10 seconds and 20 KB. Private voice notes are encrypted.',
                  ),
                  _FeatureInfoTile(
                    icon: Icons.qr_code_2,
                    title: 'Contact sharing',
                    description:
                        'Share or scan contact QR codes, or add contacts by ID.',
                  ),
                  _FeatureInfoTile(
                    icon: Icons.mark_chat_unread_outlined,
                    title: 'Delivery and unread status',
                    description:
                        'See delivery ticks and unread-message indicators.',
                  ),
                  _FeatureInfoTile(
                    icon: Icons.storage_outlined,
                    title: 'Local chat history',
                    description:
                        'Messages are stored on this device. Clear a chat or wipe local data from the menu.',
                  ),
                  _FeatureInfoTile(
                    icon: Icons.edit_outlined,
                    title: 'Personalize',
                    description:
                        'Choose your nickname and manage your contacts.',
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              style: TextButton.styleFrom(
                foregroundColor: Colors.greenAccent.shade400,
              ),
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Close'),
            ),
          ],
        ),
  );

  Future<void> _pickChat() async {
    final contacts = await hub.store.peers();
    final u = await hub.store.unread();
    if (!mounted) return;
    final accent = Colors.greenAccent.shade400;
    Widget? badge(String k) =>
        (u[k] ?? 0) > 0
            ? Text(
              '${u[k]} new',
              style: TextStyle(color: accent, fontWeight: FontWeight.w600),
            )
            : null;
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.black,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder:
          (_) => Theme(
            data: Theme.of(context).copyWith(
              colorScheme: Theme.of(context).colorScheme.copyWith(
                brightness: Brightness.dark,
                surface: Colors.black,
                onSurface: Colors.white,
                primary: accent,
              ),
              iconTheme: IconThemeData(color: accent),
              listTileTheme: ListTileThemeData(
                iconColor: accent,
                textColor: Colors.white,
                subtitleTextStyle: TextStyle(color: Colors.grey.shade400),
              ),
            ),
            child: SafeArea(
              child: ListView(
                children: [
                  Center(
                    child: Container(
                      width: 36,
                      height: 4,
                      margin: const EdgeInsets.only(top: 8, bottom: 8),
                      decoration: BoxDecoration(
                        color: accent,
                        borderRadius: BorderRadius.circular(4),
                      ),
                    ),
                  ),
                  ListTile(
                    leading: const Icon(Icons.fingerprint),
                    title: Text('My ID: ${hub.myId}'),
                    subtitle: const Text('Tap to copy and share'),
                    onTap: _copyMyId,
                  ),
                  ListTile(
                    leading: const Icon(Icons.public),
                    title: const Text('Everyone (public, Bluetooth)'),
                    trailing: badge('*'),
                    onTap: () {
                      Navigator.pop(context);
                      _openThread('*', 'Everyone');
                    },
                  ),
                  for (final c in contacts)
                    ListTile(
                      leading: Icon(
                        Icons.person,
                        color:
                            hub.mesh.peers.containsKey(c['id'])
                                ? Colors.green
                                : Colors.grey,
                      ),
                      title: Text('${c['nick']}'),
                      subtitle: Text(
                        '${c['id']} · ${hub.mesh.peers.containsKey(c['id']) ? "nearby" : "not nearby"}',
                      ),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (badge(c['id'] as String) case final contactBadge?)
                            contactBadge,
                          IconButton(
                            tooltip: 'Remove contact',
                            icon: Icon(
                              Icons.person_remove_outlined,
                              color: Colors.redAccent.shade100,
                            ),
                            onPressed: () => _removeContact(c),
                          ),
                        ],
                      ),
                      onTap: () {
                        Navigator.pop(context);
                        _openThread(
                          c['id'] as String,
                          c['nick'] as String? ?? c['id'] as String,
                        );
                      },
                    ),
                  ListTile(
                    leading: const Icon(Icons.qr_code_2),
                    title: const Text('Share my contact QR'),
                    onTap: () {
                      Navigator.pop(context);
                      _showMyContactQr();
                    },
                  ),
                  ListTile(
                    leading: const Icon(Icons.qr_code_scanner),
                    title: const Text('Scan contact QR'),
                    onTap: () {
                      Navigator.pop(context);
                      _scanContactQr();
                    },
                  ),
                  ListTile(
                    leading: const Icon(Icons.person_add),
                    title: const Text('Add contact by ID (internet)'),
                    onTap: () {
                      Navigator.pop(context);
                      _addContactById();
                    },
                  ),
                ],
              ),
            ),
          ),
    );
  }

  Future<void> _addContactById() async {
    final id = await _ask('Contact ID');
    if (id == null || id.trim().isEmpty || !mounted) return;
    String? error;
    try {
      error = await hub.addContact(id);
    } catch (e) {
      error = 'Could not add contact: $e';
    }
    if (!mounted) return;
    _showNotice(
      error ?? 'Contact added.',
      icon:
          error == null
              ? Icons.person_add_alt_1_rounded
              : Icons.error_outline_rounded,
      color: error == null ? null : Colors.orangeAccent,
    );
    if (error == null) await _reload();
  }

  Future<void> _showMyContactQr() => showDialog<void>(
    context: context,
    builder:
        (dialogContext) => AlertDialog(
          title: const Text('Share your contact'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              QrImageView(
                data: jsonEncode({
                  'v': 1,
                  'id': hub.myId,
                  'nick': hub.nick,
                  'pub': hub.crypto.pubB64,
                }),
                size: 220,
                backgroundColor: Colors.white,
              ),
              const SizedBox(height: 12),
              Text(
                hub.nick,
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
              SelectableText(
                hub.myId,
                style: const TextStyle(color: Colors.grey),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Close'),
            ),
          ],
        ),
  );

  Future<void> _scanContactQr() async {
    final payload = await Navigator.of(context).push<String>(
      MaterialPageRoute<String>(builder: (_) => const ContactQrScannerPage()),
    );
    if (payload == null || !mounted) return;
    String? error;
    try {
      error = await hub.addContactFromQr(payload);
    } catch (e) {
      error = 'Could not add contact: $e';
    }
    if (!mounted) return;
    _showNotice(
      error ?? 'Contact added.',
      icon:
          error == null
              ? Icons.person_add_alt_1_rounded
              : Icons.error_outline_rounded,
      color: error == null ? null : Colors.orangeAccent,
    );
    if (error == null) await _reload();
  }

  Future<bool> _removeContact(
    Map<String, Object?> contact, {
    bool closeParent = true,
  }) async {
    final id = contact['id'] as String;
    final nick = contact['nick'] as String? ?? id;
    final confirmed =
        await showDialog<bool>(
          context: context,
          builder:
              (dialogContext) => AlertDialog(
                title: Text('Remove $nick?'),
                content: const Text(
                  'This removes the contact from your list. Chat history stays on this phone.',
                ),
                actions: [
                  TextButton(
                    onPressed: () => Navigator.pop(dialogContext, false),
                    child: const Text('Cancel'),
                  ),
                  TextButton(
                    onPressed: () => Navigator.pop(dialogContext, true),
                    child: const Text('Remove'),
                  ),
                ],
              ),
        ) ??
        false;
    if (!confirmed) return false;

    try {
      await hub.removeContact(id);
    } catch (e) {
      if (mounted) {
        _showNotice(
          'Could not remove contact: $e',
          icon: Icons.error_outline_rounded,
          color: Colors.redAccent,
        );
      }
      return false;
    }
    if (!mounted) return false;
    if (chat == id) {
      setState(() {
        chat = '*';
        chatName = 'public';
        viewingThread = false;
      });
      await _reload();
    }
    if (!mounted) return true;
    if (closeParent) Navigator.pop(context);
    _showNotice(
      '$nick removed from contacts.',
      icon: Icons.person_remove_outlined,
    );
    return true;
  }

  void _openContactsPage() {
    Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder:
            (_) => ContactsPage(
              contacts: contacts,
              onRemove:
                  (contact) => _removeContact(contact, closeParent: false),
              onMessage: (contact) {
                final id = contact['id'] as String;
                _openThread(id, _contactDisplayName(contact));
              },
              onExchangeQr: _exchangeContactQr,
            ),
      ),
    );
  }

  Future<List<Map<String, Object?>>> _exchangeContactQr() async {
    final action = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: const Color(0xFF171D27),
      builder:
          (sheetContext) => SafeArea(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                ListTile(
                  leading: const Icon(Icons.qr_code_2),
                  title: const Text('Share my contact QR'),
                  onTap: () => Navigator.pop(sheetContext, 'share'),
                ),
                ListTile(
                  leading: const Icon(Icons.qr_code_scanner),
                  title: const Text('Scan a contact QR'),
                  onTap: () => Navigator.pop(sheetContext, 'scan'),
                ),
              ],
            ),
          ),
    );
    if (action == 'share') {
      await _showMyContactQr();
    } else if (action == 'scan') {
      await _scanContactQr();
    }
    return hub.store.peers();
  }

  String _marks(Map<String, Object?> r) {
    if (r['mine'] != 1) return '';
    final tick =
        {'pending': ' ⏳', 'sent': ' ✓', 'delivered': ' ✓✓'}[r['status']] ?? '';
    return r['peer'] == '*'
        ? tick
        : '$tick${r['route'] == 'internet' ? ' ☁' : ''}';
  }

  Widget _buildLandingPage() {
    const background = Color(0xFF0D1119);
    final green = Colors.greenAccent.shade400;
    const titles = ['Messages', 'Nearby', 'Channels', 'Settings'];
    const icons = [
      Icons.forum_rounded,
      Icons.wifi_tethering_rounded,
      Icons.cell_tower_rounded,
      Icons.tune_rounded,
    ];
    final queuedThreads =
        conversations.where((r) => (r['queued_count'] as int? ?? 0) > 0).length;

    return Scaffold(
      backgroundColor: background,
      appBar: AppBar(
        backgroundColor: background,
        titleSpacing: 18,
        title: Row(
          children: [
            Icon(icons[selectedTab], color: green, size: 21),
            const SizedBox(width: 9),
            Text(
              titles[selectedTab],
              style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w700),
            ),
          ],
        ),
        actions: [
          Container(
            alignment: Alignment.center,
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
            decoration: BoxDecoration(
              color: const Color(0xFF14251F),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: green.withValues(alpha: 0.35)),
            ),
            child: Text(
              'BLE: ${up ? hub.mesh.peers.length : 0} PEERS',
              style: TextStyle(
                color: green,
                fontSize: 9,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          IconButton(
            tooltip: 'Nearby peers',
            onPressed: () => _selectTab(1),
            icon: const Icon(Icons.hub_rounded),
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: Column(
        children: [
          if (selectedTab != 1) _buildConnectionSummary(green),
          Expanded(
            child: switch (selectedTab) {
              0 => _buildMessagesTab(green, queuedThreads),
              1 => _buildNearbyTab(green),
              2 => _buildChannelsTab(green),
              _ => _buildSettingsTab(green),
            },
          ),
        ],
      ),
      bottomNavigationBar: _buildBottomNavigation(green),
    );
  }

  Widget _buildConnectionSummary(Color green) => Container(
    margin: const EdgeInsets.fromLTRB(14, 4, 14, 10),
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
    decoration: BoxDecoration(
      color: const Color(0xFF171D27),
      borderRadius: BorderRadius.circular(12),
      border: Border.all(color: const Color(0xFF293342)),
    ),
    child: Row(
      children: [
        Icon(
          up && hub.mesh.links > 0
              ? Icons.bluetooth_connected
              : Icons.bluetooth_searching,
          size: 16,
          color: green,
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            up
                ? '$status · ${hub.mesh.links} links · cloud ${hub.cloud.ready ? "on" : "off"}'
                : status,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(color: Colors.grey.shade300, fontSize: 11),
          ),
        ),
        if (denied)
          TextButton(
            onPressed: () => hub.mesh.central.showAppSettings(),
            child: const Text('Settings'),
          ),
      ],
    ),
  );

  Widget _buildMessagesTab(Color green, int queuedThreads) {
    final query = searchInput.text.trim().toLowerCase();
    final visibleThreads =
        conversations.where((row) {
          final queued = (row['queued_count'] as int? ?? 0) > 0;
          final matchesQueue = !queuedOnly || queued;
          final haystack =
              '${row['conversation_name']} ${row['peer']} ${row['text']}'
                  .toLowerCase();
          return matchesQueue && (query.isEmpty || haystack.contains(query));
        }).toList();

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14),
          child: Row(
            children: [
              Expanded(
                child: TextField(
                  controller: searchInput,
                  onChanged: (_) => setState(() {}),
                  style: const TextStyle(fontSize: 13),
                  decoration: InputDecoration(
                    isDense: true,
                    prefixIcon: const Icon(Icons.search, size: 18),
                    hintText: 'Search local messages…',
                    contentPadding: const EdgeInsets.symmetric(vertical: 12),
                    filled: true,
                    fillColor: const Color(0xFF0A0E15),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(10),
                      borderSide: const BorderSide(color: Color(0xFF293342)),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(10),
                      borderSide: const BorderSide(color: Color(0xFF293342)),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Container(
                decoration: BoxDecoration(
                  color: green,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: IconButton(
                  tooltip: 'New conversation',
                  onPressed: up ? _pickChat : null,
                  color: const Color(0xFF0D1119),
                  icon: const Icon(Icons.edit_square),
                ),
              ),
            ],
          ),
        ),
        if (pendingCount > 0)
          Container(
            margin: const EdgeInsets.fromLTRB(14, 12, 14, 0),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: const Color(0xFF211D18),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: const Color(0xFF6D4B22)),
            ),
            child: Row(
              children: [
                const Icon(
                  Icons.outbox_rounded,
                  color: Colors.orangeAccent,
                  size: 18,
                ),
                const SizedBox(width: 9),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Offline Store-and-Forward Queue',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      Text(
                        '$pendingCount packet${pendingCount == 1 ? '' : 's'} waiting for peer proximity',
                        style: const TextStyle(
                          color: Colors.orangeAccent,
                          fontSize: 10,
                        ),
                      ),
                    ],
                  ),
                ),
                TextButton(
                  onPressed: () => setState(() => queuedOnly = true),
                  child: const Text('View'),
                ),
              ],
            ),
          ),
        Padding(
          padding: const EdgeInsets.fromLTRB(14, 10, 14, 8),
          child: Row(
            children: [
              _filterChip('All', conversations.length, false, green),
              const SizedBox(width: 7),
              _filterChip('Queued', queuedThreads, true, green),
            ],
          ),
        ),
        Expanded(
          child:
              visibleThreads.isEmpty
                  ? _buildEmptyMessages(green, query.isNotEmpty)
                  : ListView.separated(
                    padding: const EdgeInsets.fromLTRB(14, 0, 14, 12),
                    itemCount: visibleThreads.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 6),
                    itemBuilder:
                        (_, index) => _buildConversationTile(
                          visibleThreads[index],
                          green,
                        ),
                  ),
        ),
      ],
    );
  }

  Widget _filterChip(String label, int count, bool queued, Color green) =>
      ChoiceChip(
        label: Text('$label ($count)'),
        selected: queuedOnly == queued,
        onSelected: (_) => setState(() => queuedOnly = queued),
        labelStyle: TextStyle(
          color: queuedOnly == queued ? green : Colors.grey.shade300,
          fontSize: 11,
          fontWeight: FontWeight.w600,
        ),
        backgroundColor: const Color(0xFF202631),
        selectedColor: const Color(0xFF17382E),
        side: BorderSide(
          color:
              queuedOnly == queued
                  ? green.withValues(alpha: 0.7)
                  : Colors.transparent,
        ),
        visualDensity: VisualDensity.compact,
        padding: const EdgeInsets.symmetric(horizontal: 3),
      );

  Widget _buildConversationTile(Map<String, Object?> row, Color green) {
    final peer = row['peer'] as String;
    final name = row['conversation_name'] as String? ?? peer;
    final isMine = row['mine'] == 1;
    final queued = (row['queued_count'] as int? ?? 0) > 0;
    final unreadCount = row['unread_count'] as int? ?? 0;
    final preview =
        row['kind'] == 'v'
            ? 'Audio note'
            : '${isMine ? 'You: ' : ''}${row['text'] as String? ?? ''}';
    final nearby = up && hub.mesh.peers.containsKey(peer);
    final initial = _initials(name);

    return Container(
      decoration: BoxDecoration(
        color: const Color(0xFF171D27),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFF293342)),
      ),
      child: ListTile(
        onTap: () => _openThread(peer, peer == '*' ? 'Everyone' : name),
        contentPadding: const EdgeInsets.symmetric(horizontal: 11, vertical: 2),
        leading: Stack(
          clipBehavior: Clip.none,
          children: [
            CircleAvatar(
              radius: 17,
              backgroundColor:
                  peer == '*'
                      ? const Color(0xFF16483B)
                      : const Color(0xFF302453),
              child: Text(
                initial,
                style: TextStyle(color: green, fontSize: 10),
              ),
            ),
            if (nearby)
              Positioned(
                right: -1,
                bottom: -1,
                child: Container(
                  width: 9,
                  height: 9,
                  decoration: BoxDecoration(
                    color: green,
                    shape: BoxShape.circle,
                    border: Border.all(color: const Color(0xFF171D27)),
                  ),
                ),
              ),
          ],
        ),
        title: Row(
          children: [
            Flexible(
              child: Text(
                name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            if (queued) ...[
              const SizedBox(width: 6),
              const Text(
                'QUEUED',
                style: TextStyle(
                  color: Colors.orangeAccent,
                  fontSize: 8,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ],
        ),
        subtitle: Padding(
          padding: const EdgeInsets.only(top: 3),
          child: Text(
            preview,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(color: Colors.grey.shade300, fontSize: 11),
          ),
        ),
        trailing: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Text(
              _formatThreadTime((row['ts'] as int?) ?? 0),
              style: TextStyle(color: Colors.grey.shade400, fontSize: 9),
            ),
            const SizedBox(height: 5),
            if (unreadCount > 0)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(
                  color: green,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  '$unreadCount',
                  style: const TextStyle(
                    color: Color(0xFF0D1119),
                    fontSize: 9,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              )
            else
              _deliveryIndicator(row, green),
          ],
        ),
      ),
    );
  }

  Widget _deliveryIndicator(Map<String, Object?> row, Color green) {
    if (row['mine'] != 1) return const SizedBox(height: 12);
    final pending = row['status'] == 'pending';
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(
          pending ? Icons.schedule_rounded : Icons.done_all_rounded,
          color: pending ? Colors.orangeAccent : green,
          size: 13,
        ),
        if (row['route'] == 'internet')
          const Icon(
            Icons.cloud_done_outlined,
            color: Colors.lightBlueAccent,
            size: 12,
          ),
      ],
    );
  }

  Widget _buildEmptyMessages(Color green, bool searching) => Center(
    child: Padding(
      padding: const EdgeInsets.all(28),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            searching ? Icons.search_off_rounded : Icons.forum_outlined,
            color: green.withValues(alpha: 0.7),
            size: 42,
          ),
          const SizedBox(height: 12),
          Text(
            searching ? 'No matching conversations' : 'Your inbox is quiet',
            style: const TextStyle(
              color: Colors.white,
              fontSize: 15,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            searching
                ? 'Try another name or message.'
                : 'Start a chat with a nearby peer or open the public channel.',
            textAlign: TextAlign.center,
            style: TextStyle(color: Colors.grey.shade400, fontSize: 12),
          ),
          if (!searching) ...[
            const SizedBox(height: 16),
            FilledButton.icon(
              onPressed: up ? _pickChat : null,
              icon: const Icon(Icons.edit_square),
              label: const Text('New conversation'),
            ),
          ],
        ],
      ),
    ),
  );

  Widget _buildNearbyTab(Color green) {
    final Map<String, String> directPeers =
        up ? hub.mesh.directPeers : <String, String>{};
    final savedIds = contacts.map((contact) => contact['id'] as String).toSet();
    final connectedPeripheralIds =
        up
            ? hub.mesh.directPeerUuids.values
                .map((uuid) => uuid.toString())
                .toSet()
            : <String>{};
    final discoveredPeers =
        up
            ? hub.mesh.peers.entries
                .where(
                  (peer) =>
                      !savedIds.contains(peer.key) &&
                      !directPeers.containsKey(peer.key),
                )
                .toList()
            : <MapEntry<String, String>>[];
    final unidentifiedDevices =
        up
            ? hub.mesh.discoveredDevices.values
                .where(
                  (device) =>
                      !connectedPeripheralIds.contains(device.peripheralId) &&
                      _peerIdForPrefix(device.idPrefix) == null,
                )
                .toList()
            : <NearbyAdvertisement>[];
    final discoveredCount = discoveredPeers.length + unidentifiedDevices.length;
    final bluetoothOn = up && hub.mesh.central.state.name == 'poweredOn';

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(14, 2, 14, 10),
          child: Row(
            children: [
              _nearbyStatusChip(
                up && hub.mesh.discoveryActive ? 'Scanning' : 'Paused',
                active: up && hub.mesh.discoveryActive,
                green: green,
              ),
              const SizedBox(width: 6),
              _nearbyStatusChip(
                !up
                    ? 'BT …'
                    : bluetoothOn
                    ? 'BT On'
                    : 'BT Off',
                active: bluetoothOn,
                green: green,
              ),
              const SizedBox(width: 6),
              _nearbyStatusChip(
                denied
                    ? 'No Perm'
                    : up
                    ? 'Perm OK'
                    : '…',
                active: up && !denied,
                warning: denied,
                green: green,
              ),
              const Spacer(),
              TextButton.icon(
                onPressed: up ? _scanContactQr : null,
                style: TextButton.styleFrom(
                  visualDensity: VisualDensity.compact,
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                ),
                icon: const Icon(Icons.qr_code_scanner, size: 14),
                label: const Text('Scan QR', style: TextStyle(fontSize: 10)),
              ),
            ],
          ),
        ),
        _buildRadarPanel(
          green,
          directLinkCount: up ? hub.mesh.links : 0,
          advertiserCount: up ? hub.mesh.discoveredDevices.length : 0,
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 7),
          child: Row(
            children: [
              Text(
                'Connected Peers (${directPeers.length})',
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w700,
                  fontSize: 12,
                ),
              ),
              const Spacer(),
              Text(
                'DIRECT GATT',
                style: TextStyle(
                  color: green,
                  fontSize: 9,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.6,
                ),
              ),
            ],
          ),
        ),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(14, 0, 14, 12),
            children: [
              if (directPeers.isEmpty)
                _nearbyEmptyRow(
                  up && hub.mesh.links > 0
                      ? 'Link established · identifying peer…'
                      : 'No direct peers connected yet.',
                )
              else
                for (final peer in directPeers.entries)
                  _buildDirectPeerCard(peer.key, peer.value, green),
              Padding(
                padding: const EdgeInsets.fromLTRB(2, 14, 2, 7),
                child: Row(
                  children: [
                    Text(
                      'Discovered Nearby ($discoveredCount)',
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w700,
                        fontSize: 12,
                      ),
                    ),
                    const Spacer(),
                    Text(
                      'NOT IN CONTACTS',
                      style: TextStyle(
                        color: Colors.grey.shade500,
                        fontSize: 8,
                        letterSpacing: 0.5,
                      ),
                    ),
                  ],
                ),
              ),
              if (discoveredPeers.isEmpty && unidentifiedDevices.isEmpty)
                _nearbyEmptyRow(
                  up && hub.mesh.discoveryActive
                      ? 'No new devices found. Keep both apps open nearby.'
                      : 'Turn Bluetooth on and allow Nearby Devices access.',
                )
              else ...[
                for (final peer in discoveredPeers)
                  _buildDiscoveredPeerCard(peer.key, peer.value, green),
                for (final device in unidentifiedDevices)
                  _buildUnidentifiedDeviceCard(device, green),
              ],
            ],
          ),
        ),
      ],
    );
  }

  Widget _nearbyStatusChip(
    String label, {
    required bool active,
    required Color green,
    bool warning = false,
  }) {
    final color =
        warning
            ? Colors.orangeAccent
            : active
            ? green
            : Colors.grey.shade400;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
      decoration: BoxDecoration(
        color: active ? const Color(0xFF14251F) : const Color(0xFF202631),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color:
              active || warning
                  ? color.withValues(alpha: 0.35)
                  : Colors.transparent,
        ),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 9,
          color: color,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }

  Widget _buildRadarPanel(
    Color green, {
    required int directLinkCount,
    required int advertiserCount,
  }) => Container(
    margin: const EdgeInsets.symmetric(horizontal: 14),
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
    decoration: BoxDecoration(
      color: const Color(0xFF0A0E15),
      borderRadius: BorderRadius.circular(14),
      border: Border.all(color: const Color(0xFF293342)),
    ),
    child: Row(
      children: [
        SizedBox(
          width: 92,
          height: 92,
          child: CustomPaint(
            painter: _MeshRadarPainter(
              color: green,
              peerCount: advertiserCount,
            ),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                'AIRLINK MESH RADAR',
                style: TextStyle(
                  color: green,
                  fontSize: 9,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 1,
                ),
              ),
              const SizedBox(height: 5),
              Text(
                up && hub.mesh.discoveryActive
                    ? 'Scanning for peers'
                    : 'Mesh discovery paused',
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                '$directLinkCount direct GATT links · $advertiserCount nearby advertisers',
                style: TextStyle(
                  color: Colors.grey.shade400,
                  fontSize: 10,
                  height: 1.35,
                ),
              ),
              if (up && hub.mesh.lastError.isNotEmpty) ...[
                const SizedBox(height: 3),
                Text(
                  hub.mesh.lastError,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Colors.orangeAccent,
                    fontSize: 9,
                  ),
                ),
              ],
            ],
          ),
        ),
      ],
    ),
  );

  Widget _nearbyEmptyRow(String message) => Container(
    margin: const EdgeInsets.only(bottom: 6),
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 13),
    decoration: BoxDecoration(
      color: const Color(0xFF171D27),
      borderRadius: BorderRadius.circular(12),
      border: Border.all(color: const Color(0xFF293342)),
    ),
    child: Text(
      message,
      style: TextStyle(color: Colors.grey.shade400, fontSize: 10),
    ),
  );

  Widget _buildDirectPeerCard(String id, String nick, Color green) {
    final uuid = hub.mesh.directPeerUuids[id];
    final signal = uuid == null ? null : hub.mesh.discoveredDevices[uuid]?.rssi;
    return Container(
      margin: const EdgeInsets.only(bottom: 6),
      decoration: BoxDecoration(
        color: const Color(0xFF171D27),
        borderRadius: BorderRadius.circular(13),
        border: Border.all(color: green.withValues(alpha: 0.45)),
      ),
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 1),
        leading: CircleAvatar(
          radius: 16,
          backgroundColor: const Color(0xFF16483B),
          child: Text(
            _initials(nick),
            style: TextStyle(color: green, fontSize: 10),
          ),
        ),
        title: Text(
          nick,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
        ),
        subtitle: Text(
          '${signal == null ? 'Signal unavailable' : '$signal dBm'} · Direct GATT · Mesh active',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            color: Colors.grey.shade300,
            fontSize: 9,
            fontFamily: 'monospace',
          ),
        ),
        trailing: TextButton(
          onPressed: () => _openThread(id, nick),
          style: TextButton.styleFrom(
            backgroundColor: green,
            foregroundColor: const Color(0xFF0D1119),
            minimumSize: const Size(44, 30),
            padding: const EdgeInsets.symmetric(horizontal: 10),
            visualDensity: VisualDensity.compact,
          ),
          child: const Text('Chat', style: TextStyle(fontSize: 10)),
        ),
      ),
    );
  }

  Widget _buildDiscoveredPeerCard(String id, String nick, Color green) =>
      Container(
        margin: const EdgeInsets.only(bottom: 6),
        decoration: BoxDecoration(
          color: const Color(0xFF171D27),
          borderRadius: BorderRadius.circular(13),
          border: Border.all(color: const Color(0xFF293342)),
        ),
        child: ListTile(
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 10,
            vertical: 1,
          ),
          leading: CircleAvatar(
            radius: 16,
            backgroundColor: const Color(0xFF202631),
            child: Text(
              _initials(nick),
              style: TextStyle(color: Colors.grey.shade300, fontSize: 10),
            ),
          ),
          title: Text(
            nick,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
          ),
          subtitle: Text(
            '${id.length > 6 ? id.substring(0, 6) : id}… · Mesh peer',
            style: TextStyle(
              color: Colors.grey.shade400,
              fontSize: 9,
              fontFamily: 'monospace',
            ),
          ),
          trailing: TextButton(
            onPressed: () => _addNearbyContact(id),
            style: TextButton.styleFrom(
              backgroundColor: const Color(0xFF202631),
              foregroundColor: green,
              minimumSize: const Size(78, 30),
              padding: const EdgeInsets.symmetric(horizontal: 8),
              visualDensity: VisualDensity.compact,
            ),
            child: const Text('Add Contact', style: TextStyle(fontSize: 9)),
          ),
        ),
      );

  Widget _buildUnidentifiedDeviceCard(
    NearbyAdvertisement device,
    Color green,
  ) => Container(
    margin: const EdgeInsets.only(bottom: 6),
    decoration: BoxDecoration(
      color: const Color(0xFF171D27),
      borderRadius: BorderRadius.circular(13),
      border: Border.all(color: const Color(0xFF293342)),
    ),
    child: ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 1),
      leading: CircleAvatar(
        radius: 16,
        backgroundColor: const Color(0xFF202631),
        child: Icon(Icons.bluetooth_searching, size: 15, color: green),
      ),
      title: Text(
        device.name?.trim().isNotEmpty == true
            ? device.name!
            : 'Nearby BLE device',
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
      ),
      subtitle: Text(
        '${device.rssi} dBm · Waiting for identity',
        style: TextStyle(
          color: Colors.grey.shade400,
          fontSize: 9,
          fontFamily: 'monospace',
        ),
      ),
      trailing: TextButton(
        onPressed: up ? _scanContactQr : null,
        style: TextButton.styleFrom(
          backgroundColor: const Color(0xFF202631),
          foregroundColor: green,
          minimumSize: const Size(70, 30),
          padding: const EdgeInsets.symmetric(horizontal: 8),
          visualDensity: VisualDensity.compact,
        ),
        child: const Text('Scan QR', style: TextStyle(fontSize: 9)),
      ),
    ),
  );

  String? _peerIdForPrefix(String? prefix) {
    if (!up || prefix == null || prefix.isEmpty) return null;
    final matches =
        hub.mesh.peers.keys.where((id) => id.startsWith(prefix)).toList();
    return matches.length == 1 ? matches.single : null;
  }

  Future<void> _addNearbyContact(String id) async {
    String? error;
    try {
      error = await hub.addNearbyContact(id);
    } catch (e) {
      error = 'Could not add contact: $e';
    }
    if (!mounted) return;
    _showNotice(
      error ?? 'Contact added.',
      icon:
          error == null
              ? Icons.person_add_alt_1_rounded
              : Icons.error_outline_rounded,
      color: error == null ? null : Colors.orangeAccent,
    );
    if (error == null) await _reload();
  }

  Widget _buildChannelsTab(Color green) => ListView(
    padding: const EdgeInsets.fromLTRB(14, 2, 14, 16),
    children: [
      Text(
        'Public spaces on the local mesh',
        style: TextStyle(color: Colors.grey.shade400, fontSize: 12),
      ),
      const SizedBox(height: 12),
      Container(
        decoration: BoxDecoration(
          color: const Color(0xFF171D27),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: const Color(0xFF293342)),
        ),
        child: ListTile(
          onTap: () => _openThread('*', 'Everyone'),
          leading: Icon(Icons.tag_rounded, color: green),
          title: const Text('Everyone'),
          subtitle: Text(
            'Public messages shared with nearby peers over Bluetooth.',
            style: TextStyle(color: Colors.grey.shade400, fontSize: 11),
          ),
          trailing: const Icon(Icons.chevron_right),
        ),
      ),
      const SizedBox(height: 10),
      Container(
        decoration: BoxDecoration(
          color: const Color(0xFF171D27),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: const Color(0xFF293342)),
        ),
        child: ListTile(
          onTap: _openContactsPage,
          leading: Icon(Icons.contacts_outlined, color: green),
          title: const Text('Contacts'),
          subtitle: Text(
            'View saved contact IDs and remove contacts.',
            style: TextStyle(color: Colors.grey.shade400, fontSize: 11),
          ),
          trailing: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                '${contacts.length}',
                style: TextStyle(color: Colors.grey.shade400, fontSize: 12),
              ),
              const SizedBox(width: 8),
              const Icon(Icons.chevron_right),
            ],
          ),
        ),
      ),
    ],
  );

  Widget _buildSettingsTab(Color green) => ListView(
    padding: const EdgeInsets.fromLTRB(14, 2, 14, 16),
    children: [
      _settingTile(
        Icons.fingerprint_rounded,
        'My AirLink ID',
        up ? hub.myId : 'Starting…',
        up ? _copyMyId : null,
        green,
      ),
      _settingTile(
        Icons.edit_outlined,
        'Nickname',
        up ? hub.nick : 'Loading profile…',
        up ? () => _menu('nick') : null,
        green,
      ),
      _settingTile(
        Icons.qr_code_2,
        'Share contact QR',
        'Let a nearby person add you without internet',
        up ? _showMyContactQr : null,
        green,
      ),
      _settingTile(
        Icons.qr_code_scanner,
        'Scan contact QR',
        'Add a contact while offline',
        up ? _scanContactQr : null,
        green,
      ),
      _settingTile(
        Icons.person_add_alt_1_outlined,
        'Add contact by ID',
        'Find a contact online using their AirLink ID',
        up ? _addContactById : null,
        green,
      ),
      _settingTile(
        Icons.info_outline,
        'About AirLink Chat',
        'Offline Bluetooth mesh and private messaging',
        _showInfo,
        green,
      ),
      _settingTile(
        Icons.delete_forever_outlined,
        'Wipe all data',
        'Delete local chats, contacts, keys, and cloud profile',
        () => _menu('wipe'),
        Colors.redAccent.shade100,
      ),
    ],
  );

  Widget _settingTile(
    IconData icon,
    String title,
    String subtitle,
    VoidCallback? onTap,
    Color color,
  ) => Container(
    margin: const EdgeInsets.only(bottom: 7),
    decoration: BoxDecoration(
      color: const Color(0xFF171D27),
      borderRadius: BorderRadius.circular(13),
      border: Border.all(color: const Color(0xFF293342)),
    ),
    child: ListTile(
      onTap: onTap,
      leading: Icon(icon, color: color),
      title: Text(title, style: const TextStyle(fontSize: 13)),
      subtitle: Text(
        subtitle,
        style: TextStyle(color: Colors.grey.shade400, fontSize: 10),
      ),
      trailing: const Icon(Icons.chevron_right, size: 18),
    ),
  );

  Widget _buildBottomNavigation(Color green) {
    const labels = ['Messages', 'Nearby', 'Channels', 'Settings'];
    const icons = [
      Icons.forum_rounded,
      Icons.wifi_tethering_rounded,
      Icons.cell_tower_rounded,
      Icons.tune_rounded,
    ];
    return SafeArea(
      top: false,
      child: Container(
        height: 64,
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
        decoration: const BoxDecoration(
          color: Color(0xFF0B0F16),
          border: Border(top: BorderSide(color: Color(0xFF252D39))),
        ),
        child: Row(
          children: [
            for (var index = 0; index < labels.length; index++)
              Expanded(
                child: InkWell(
                  borderRadius: BorderRadius.circular(12),
                  onTap: () => _selectTab(index),
                  child: Container(
                    margin: const EdgeInsets.symmetric(horizontal: 3),
                    decoration: BoxDecoration(
                      color:
                          selectedTab == index
                              ? const Color(0xFF14251F)
                              : Colors.transparent,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          icons[index],
                          size: 17,
                          color:
                              selectedTab == index
                                  ? green
                                  : Colors.grey.shade400,
                        ),
                        const SizedBox(height: 2),
                        Text(
                          labels[index],
                          style: TextStyle(
                            color:
                                selectedTab == index
                                    ? green
                                    : Colors.grey.shade400,
                            fontSize: 9,
                            fontWeight:
                                selectedTab == index
                                    ? FontWeight.w700
                                    : FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  String _initials(String value) {
    final parts = value.trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty);
    final words = parts.toList();
    if (words.length > 1) {
      return '${words.first[0]}${words.last[0]}'.toUpperCase();
    }
    final trimmed = value.trim();
    if (trimmed.isEmpty) return '?';
    return trimmed
        .substring(0, trimmed.length > 2 ? 2 : trimmed.length)
        .toUpperCase();
  }

  String _formatThreadTime(int timestamp) {
    final date = DateTime.fromMillisecondsSinceEpoch(timestamp);
    final now = DateTime.now();
    if (date.year == now.year &&
        date.month == now.month &&
        date.day == now.day) {
      return '${date.hour.toString().padLeft(2, '0')}:${date.minute.toString().padLeft(2, '0')}';
    }
    final yesterday = now.subtract(const Duration(days: 1));
    if (date.year == yesterday.year &&
        date.month == yesterday.month &&
        date.day == yesterday.day) {
      return 'Yesterday';
    }
    return '${date.month}/${date.day}';
  }

  @override
  void dispose() {
    _recordTimer?.cancel();
    _playbackComplete.cancel();
    if (recording) unawaited(recorder.cancel());
    unawaited(player.dispose());
    unawaited(recorder.dispose());
    if (up) hub.mesh.stop();
    WakelockPlus.disable();
    input.dispose();
    searchInput.dispose();
    scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!viewingThread) return _buildLandingPage();

    final green = Colors.greenAccent.shade400;
    final mono = TextStyle(fontFamily: 'monospace', color: green);
    final totalUnread = unread.values.fold(0, (a, b) => a + b);
    return PopScope<Object?>(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && viewingThread) _closeThread();
      },
      child: Scaffold(
        backgroundColor: const Color(0xFF0D1119),
        appBar: AppBar(
          backgroundColor: const Color(0xFF0D1119),
          automaticallyImplyLeading: false,
          leading: IconButton(
            tooltip: 'Back to messages',
            onPressed: _closeThread,
            icon: const Icon(Icons.arrow_back, color: Colors.white),
          ),
          title: Text(
            chatName,
            style: mono.copyWith(fontSize: 15),
            overflow: TextOverflow.ellipsis,
          ),
          actions: [
            TextButton.icon(
              onPressed:
                  up && !recording && _pendingVoice == null ? _pickChat : null,
              icon: Icon(Icons.people, color: green),
              label: Text(
                '${up ? hub.mesh.peers.length : 0}${totalUnread > 0 ? " ●" : ""}',
                style: mono,
              ),
            ),
            Theme(
              data: Theme.of(context).copyWith(
                popupMenuTheme: PopupMenuThemeData(
                  color: Colors.grey.shade900,
                  surfaceTintColor: Colors.black,
                  textStyle: const TextStyle(color: Colors.white),
                  iconColor: green,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
              ),
              child: PopupMenuButton<String>(
                icon: Icon(Icons.more_vert, color: green),
                enabled: up,
                onSelected: _menu,
                itemBuilder:
                    (_) => [
                      PopupMenuItem(
                        value: 'info',
                        child: Row(
                          children: [
                            Icon(Icons.info_outline, color: green, size: 20),
                            const SizedBox(width: 12),
                            const Text(
                              'Info',
                              style: TextStyle(color: Colors.white),
                            ),
                          ],
                        ),
                      ),
                      PopupMenuItem(
                        value: 'nick',
                        child: Row(
                          children: [
                            Icon(Icons.edit_outlined, color: green, size: 20),
                            const SizedBox(width: 12),
                            const Text(
                              'Change nickname',
                              style: TextStyle(color: Colors.white),
                            ),
                          ],
                        ),
                      ),
                      PopupMenuItem(
                        value: 'clear',
                        child: Row(
                          children: [
                            Icon(
                              Icons.delete_sweep_outlined,
                              color: green,
                              size: 20,
                            ),
                            const SizedBox(width: 12),
                            const Text(
                              'Clear this chat',
                              style: TextStyle(color: Colors.white),
                            ),
                          ],
                        ),
                      ),
                      PopupMenuItem(
                        value: 'wipe',
                        child: Row(
                          children: [
                            Icon(
                              Icons.delete_forever_outlined,
                              color: Colors.redAccent.shade100,
                              size: 20,
                            ),
                            const SizedBox(width: 12),
                            const Text(
                              'Wipe all data',
                              style: TextStyle(color: Colors.white),
                            ),
                          ],
                        ),
                      ),
                    ],
              ),
            ),
          ],
        ),
        body: Column(
          children: [
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(6),
              color: Colors.grey.shade900,
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      up
                          ? '$status · ${hub.mesh.links} links · cloud ${hub.cloud.ready ? "on" : "off"} · #$chatName'
                          : status,
                      style: mono.copyWith(fontSize: 12),
                    ),
                  ),
                  if (denied)
                    TextButton(
                      onPressed: () => hub.mesh.central.showAppSettings(),
                      child: const Text(
                        'Open settings',
                        style: TextStyle(color: Colors.orangeAccent),
                      ),
                    ),
                ],
              ),
            ),
            Expanded(
              child: ListView.builder(
                controller: scroll,
                padding: const EdgeInsets.all(8),
                itemCount: rows.length,
                itemBuilder: (_, i) {
                  final r = rows[i];
                  final t = DateTime.fromMillisecondsSinceEpoch(r['ts'] as int);
                  final time =
                      '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';
                  final color =
                      r['mine'] == 1
                          ? Colors.orangeAccent
                          : r['peer'] != '*'
                          ? Colors.purpleAccent.shade100
                          : green;
                  if (r['kind'] == 'v') {
                    return Padding(
                      padding: const EdgeInsets.symmetric(vertical: 3),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                        decoration: BoxDecoration(
                          color: Colors.grey.shade900,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Expanded(
                              child: Text(
                                '[$time] <${r['nick']}>',
                                style: mono,
                              ),
                            ),
                            IconButton(
                              tooltip:
                                  _playingVoiceId == r['id'] &&
                                          player.state == PlayerState.playing
                                      ? 'Pause voice note'
                                      : 'Play voice note',
                              onPressed:
                                  () => _toggleVoicePlayback(
                                    r['id'] as String,
                                    r['text'] as String,
                                  ),
                              icon: Icon(
                                _playingVoiceId == r['id'] &&
                                        player.state == PlayerState.playing
                                    ? Icons.pause_rounded
                                    : Icons.play_arrow_rounded,
                                color: color,
                              ),
                            ),
                            Text(
                              'Voice note${_marks(r)}',
                              style: mono.copyWith(color: color),
                            ),
                          ],
                        ),
                      ),
                    );
                  }
                  return Padding(
                    padding: const EdgeInsets.symmetric(vertical: 2),
                    child: Text(
                      '[$time] <${r['nick']}> ${r['text']}${_marks(r)}',
                      style: mono.copyWith(color: color),
                    ),
                  );
                },
              ),
            ),
            if (recording)
              SafeArea(
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Recording · ${_recordingSeconds}s / ${maxVoiceNoteDuration.inSeconds}s',
                        style: mono,
                        textAlign: TextAlign.center,
                      ),
                    ),
                    IconButton(
                      tooltip: 'Stop recording',
                      onPressed: _stopRecording,
                      icon: Icon(Icons.stop_circle_outlined, color: green),
                    ),
                    IconButton(
                      tooltip: 'Discard recording',
                      onPressed: _discardRecording,
                      icon: const Icon(
                        Icons.delete_outline,
                        color: Colors.redAccent,
                      ),
                    ),
                  ],
                ),
              )
            else if (_pendingVoice != null)
              SafeArea(
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Voice note ready · ${(_pendingVoice!.length / 1024).toStringAsFixed(1)} KB',
                        style: mono,
                        textAlign: TextAlign.center,
                      ),
                    ),
                    IconButton(
                      tooltip: 'Discard voice note',
                      onPressed: sendingVoice ? null : _discardRecording,
                      icon: const Icon(
                        Icons.delete_outline,
                        color: Colors.redAccent,
                      ),
                    ),
                    IconButton(
                      tooltip: 'Send voice note',
                      onPressed: up && !sendingVoice ? _sendVoiceNote : null,
                      icon:
                          sendingVoice
                              ? const SizedBox(
                                width: 20,
                                height: 20,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              )
                              : Icon(Icons.send, color: green),
                    ),
                  ],
                ),
              )
            else
              SafeArea(
                child: Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: input,
                        style: mono,
                        textAlignVertical: TextAlignVertical.center,
                        onSubmitted: (_) => _send(),
                        decoration: InputDecoration(
                          isDense: true,
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 8,
                          ),
                          hintText:
                              chat == '*'
                                  ? 'message everyone'
                                  : 'private message to $chatName…',
                          hintStyle: mono.copyWith(color: Colors.grey),
                        ),
                      ),
                    ),
                    IconButton(
                      tooltip: 'Record voice note',
                      onPressed: up ? _toggleRecording : null,
                      icon: Icon(Icons.mic_none, color: green),
                    ),
                    IconButton(
                      onPressed: up ? _send : null,
                      icon: Icon(Icons.send, color: green),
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

class _MeshRadarPainter extends CustomPainter {
  final Color color;
  final int peerCount;

  const _MeshRadarPainter({required this.color, required this.peerCount});

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = size.shortestSide / 2 - 5;
    final linePaint =
        Paint()
          ..color = color.withValues(alpha: 0.24)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1;

    for (final scale in [0.35, 0.68, 1.0]) {
      canvas.drawCircle(center, radius * scale, linePaint);
    }
    canvas.drawLine(
      Offset(center.dx - radius, center.dy),
      Offset(center.dx + radius, center.dy),
      linePaint,
    );
    canvas.drawLine(
      Offset(center.dx, center.dy - radius),
      Offset(center.dx, center.dy + radius),
      linePaint,
    );
    canvas.drawArc(
      Rect.fromCircle(center: center, radius: radius * 0.85),
      -math.pi / 2,
      math.pi / 3,
      false,
      Paint()
        ..color = color.withValues(alpha: 0.12)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 4,
    );

    const points = [
      Offset(0.68, 0.25),
      Offset(0.34, 0.68),
      Offset(0.82, 0.72),
      Offset(0.5, 0.17),
    ];
    for (var i = 0; i < points.length && i < peerCount; i++) {
      canvas.drawCircle(
        Offset(size.width * points[i].dx, size.height * points[i].dy),
        2.5,
        Paint()..color = i.isEven ? color : Colors.purpleAccent.shade100,
      );
    }
    canvas.drawCircle(center, 3, Paint()..color = color);
  }

  @override
  bool shouldRepaint(_MeshRadarPainter oldDelegate) =>
      color != oldDelegate.color || peerCount != oldDelegate.peerCount;
}

String _contactDisplayName(Map<String, Object?> contact) {
  final nick = (contact['nick'] as String? ?? '').trim();
  return nick.isEmpty || nick == '?' ? 'Unknown contact' : nick;
}

class ContactsPage extends StatefulWidget {
  const ContactsPage({
    required this.contacts,
    required this.onRemove,
    required this.onMessage,
    required this.onExchangeQr,
    super.key,
  });

  final List<Map<String, Object?>> contacts;
  final Future<bool> Function(Map<String, Object?> contact) onRemove;
  final void Function(Map<String, Object?> contact) onMessage;
  final Future<List<Map<String, Object?>>> Function() onExchangeQr;

  @override
  State<ContactsPage> createState() => _ContactsPageState();
}

class _ContactsPageState extends State<ContactsPage> {
  late List<Map<String, Object?>> _contacts;
  final Set<String> _removing = {};
  final Set<String> _expandedIds = {};

  @override
  void initState() {
    super.initState();
    _contacts = List.of(widget.contacts);
  }

  Future<void> _remove(Map<String, Object?> contact) async {
    final id = contact['id'] as String;
    setState(() => _removing.add(id));
    try {
      final removed = await widget.onRemove(contact);
      if (removed && mounted) {
        setState(() => _contacts.removeWhere((item) => item['id'] == id));
      }
    } finally {
      if (mounted) setState(() => _removing.remove(id));
    }
  }

  Future<void> _exchangeQr() async {
    final updatedContacts = await widget.onExchangeQr();
    if (!mounted) return;
    setState(() => _contacts = updatedContacts);
  }

  void _toggleId(String id) {
    setState(() {
      if (!_expandedIds.add(id)) _expandedIds.remove(id);
    });
  }

  void _message(Map<String, Object?> contact) {
    Navigator.of(context).pop();
    widget.onMessage(contact);
  }

  @override
  Widget build(BuildContext context) {
    const background = Color(0xFF0D1119);
    return Scaffold(
      backgroundColor: background,
      appBar: AppBar(
        backgroundColor: background,
        title: const Text('Contacts'),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: TextButton.icon(
              onPressed: _exchangeQr,
              style: TextButton.styleFrom(
                backgroundColor: Colors.greenAccent.shade400,
                foregroundColor: const Color(0xFF102019),
                padding: const EdgeInsets.symmetric(horizontal: 12),
              ),
              icon: const Icon(Icons.qr_code_2, size: 16),
              label: const Text('Exchange QR', style: TextStyle(fontSize: 12)),
            ),
          ),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 14, 18, 12),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  'Saved Contacts (${_contacts.length})',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ),
            Expanded(
              child:
                  _contacts.isEmpty
                      ? Center(
                        child: Text(
                          'No saved contacts yet.',
                          style: TextStyle(color: Colors.grey.shade500),
                        ),
                      )
                      : ListView.separated(
                        padding: const EdgeInsets.fromLTRB(14, 0, 14, 16),
                        itemCount: _contacts.length,
                        separatorBuilder:
                            (context, index) => const SizedBox(height: 8),
                        itemBuilder: (context, index) {
                          final contact = _contacts[index];
                          final id = contact['id'] as String;
                          final name = _contactDisplayName(contact);
                          final removing = _removing.contains(id);
                          final showId = _expandedIds.contains(id);
                          return Container(
                            padding: const EdgeInsets.all(14),
                            decoration: BoxDecoration(
                              color: const Color(0xFF171D27),
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(
                                color: const Color(0xFF293342),
                              ),
                            ),
                            child: Row(
                              children: [
                                Expanded(
                                  child: InkWell(
                                    onTap: () => _toggleId(id),
                                    borderRadius: BorderRadius.circular(8),
                                    child: Padding(
                                      padding: const EdgeInsets.symmetric(
                                        vertical: 4,
                                      ),
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Row(
                                            children: [
                                              Expanded(
                                                child: Text(
                                                  name,
                                                  style: const TextStyle(
                                                    color: Colors.white,
                                                    fontSize: 14,
                                                    fontWeight: FontWeight.w600,
                                                  ),
                                                ),
                                              ),
                                              Icon(
                                                showId
                                                    ? Icons.expand_less
                                                    : Icons.expand_more,
                                                color: Colors.grey.shade400,
                                                size: 19,
                                              ),
                                            ],
                                          ),
                                          if (showId) ...[
                                            const SizedBox(height: 5),
                                            Text(
                                              'ID',
                                              style: TextStyle(
                                                color: Colors.grey.shade400,
                                                fontSize: 10,
                                              ),
                                            ),
                                            const SizedBox(height: 3),
                                            SelectableText(
                                              id,
                                              style: const TextStyle(
                                                color: Colors.white,
                                                fontSize: 13,
                                                fontFamily: 'monospace',
                                              ),
                                            ),
                                          ],
                                        ],
                                      ),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 10),
                                TextButton.icon(
                                  onPressed: () => _message(contact),
                                  style: TextButton.styleFrom(
                                    backgroundColor: const Color(0xFF14251F),
                                    foregroundColor:
                                        Colors.greenAccent.shade400,
                                    minimumSize: const Size(82, 38),
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 8,
                                    ),
                                  ),
                                  icon: const Icon(
                                    Icons.chat_bubble_outline_rounded,
                                    size: 14,
                                  ),
                                  label: const Text(
                                    'Message',
                                    style: TextStyle(fontSize: 11),
                                  ),
                                ),
                                const SizedBox(width: 6),
                                TextButton.icon(
                                  onPressed:
                                      removing ? null : () => _remove(contact),
                                  style: TextButton.styleFrom(
                                    backgroundColor: const Color(0xFF85000A),
                                    foregroundColor: Colors.white,
                                    minimumSize: const Size(82, 38),
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 10,
                                    ),
                                  ),
                                  icon: const Icon(
                                    Icons.person_remove_outlined,
                                    size: 14,
                                  ),
                                  label: const Text(
                                    'Remove',
                                    style: TextStyle(fontSize: 11),
                                  ),
                                ),
                              ],
                            ),
                          );
                        },
                      ),
            ),
          ],
        ),
      ),
    );
  }
}

class ContactQrScannerPage extends StatefulWidget {
  const ContactQrScannerPage({super.key});

  @override
  State<ContactQrScannerPage> createState() => _ContactQrScannerPageState();
}

class _ContactQrScannerPageState extends State<ContactQrScannerPage> {
  final controller = MobileScannerController(
    formats: const [BarcodeFormat.qrCode],
  );
  bool handled = false;

  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: Colors.black,
    appBar: AppBar(
      backgroundColor: Colors.black,
      title: const Text('Scan contact QR'),
    ),
    body: Stack(
      fit: StackFit.expand,
      children: [
        MobileScanner(
          controller: controller,
          onDetect: (capture) {
            if (handled) return;
            for (final barcode in capture.barcodes) {
              final value = barcode.rawValue;
              if (value != null && value.isNotEmpty) {
                handled = true;
                Navigator.of(context).pop(value);
                return;
              }
            }
          },
        ),
        Align(
          alignment: Alignment.bottomCenter,
          child: Container(
            width: double.infinity,
            padding: const EdgeInsets.all(16),
            color: Colors.black.withValues(alpha: 0.7),
            child: const Text(
              'Hold the QR code inside the camera frame',
              textAlign: TextAlign.center,
              style: TextStyle(color: Colors.white),
            ),
          ),
        ),
      ],
    ),
  );
}
