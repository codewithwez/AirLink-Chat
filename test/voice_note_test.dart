import 'package:air_link_chat/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:air_link_chat/voice_note.dart';

void main() {
  test('voice notes encode and decode within the size limit', () {
    final audio = List<int>.generate(256, (i) => i);

    expect(decodeVoiceNote(encodeVoiceNote(audio)), audio);
  });

  test('voice notes reject invalid, empty, and oversized payloads', () {
    expect(decodeVoiceNote('not a voice note'), isNull);
    expect(decodeVoiceNote('$voiceNotePrefix!!!'), isNull);
    expect(decodeVoiceNote(encodeVoiceNote([])), isNull);
    expect(
      decodeVoiceNote(
        encodeVoiceNote(List<int>.filled(maxVoiceNoteBytes + 1, 0)),
      ),
      isNull,
    );
  });

  test(
    'maximum private voice note fits the Firestore ciphertext limit',
    () async {
      final crypto = Crypto();
      await crypto.initEphemeral();
      final voiceNote = encodeVoiceNote(List<int>.filled(maxVoiceNoteBytes, 0));
      final ciphertext = await crypto.encrypt(voiceNote, crypto.pubB64);

      expect(
        ciphertext.length,
        lessThanOrEqualTo(maxVoiceNoteCloudCiphertextChars),
      );
    },
  );
}
