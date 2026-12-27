import 'dart:convert';
import 'dart:typed_data';

const voiceNotePrefix = 'airlink-voice-v1:';
const maxVoiceNoteBytes = 20 * 1024;
const maxVoiceNoteCloudCiphertextChars = 50000;
const maxVoiceNoteDuration = Duration(seconds: 10);

String encodeVoiceNote(List<int> bytes) =>
    '$voiceNotePrefix${base64Encode(bytes)}';

Uint8List? decodeVoiceNote(String value) {
  if (!value.startsWith(voiceNotePrefix)) return null;
  try {
    final bytes = base64Decode(value.substring(voiceNotePrefix.length));
    if (bytes.isEmpty || bytes.length > maxVoiceNoteBytes) return null;
    return Uint8List.fromList(bytes);
  } on FormatException {
    return null;
  }
}
