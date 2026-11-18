import 'package:flutter/foundation.dart';
import 'package:speech_to_text/speech_to_text.dart';

enum VoiceStart { ok, khmerMissing, unavailable }

/// Thin wrapper around the phone's speech recognition.
///
/// Khmer ("km-KH") works on most Android phones with Google speech services.
/// When the phone has no Khmer recognizer we fall back to English and tell
/// the owner; they can also use the microphone key on their Khmer keyboard.
class VoiceInput {
  final SpeechToText _stt = SpeechToText();
  bool _initialised = false;
  bool _available = false;
  VoidCallback? _onDone;

  bool get isListening => _stt.isListening;

  Future<VoiceStart> start({
    required bool khmer,
    required void Function(String text) onText,
    required VoidCallback onDone,
  }) async {
    _onDone = onDone;
    try {
      if (!_initialised) {
        _initialised = true;
        _available = await _stt.initialize(
          onStatus: (status) {
            if (status == SpeechToText.doneStatus ||
                status == SpeechToText.notListeningStatus) {
              _onDone?.call();
            }
          },
          onError: (_) => _onDone?.call(),
        );
      }
      if (!_available) return VoiceStart.unavailable;

      final locales = await _stt.locales();
      bool matches(LocaleName l, String code) =>
          l.localeId.toLowerCase().replaceAll('_', '-').startsWith(code);
      String? english() =>
          locales.where((l) => matches(l, 'en')).firstOrNull?.localeId;

      var result = VoiceStart.ok;
      String? localeId;
      if (khmer) {
        localeId = locales.where((l) => matches(l, 'km')).firstOrNull?.localeId;
        if (localeId == null) {
          result = VoiceStart.khmerMissing;
          localeId = english();
        }
      } else {
        localeId = english();
      }

      await _stt.listen(
        onResult: (r) => onText(r.recognizedWords),
        listenOptions: SpeechListenOptions(
          localeId: localeId,
          partialResults: true,
          listenMode: ListenMode.dictation,
          pauseFor: const Duration(seconds: 4),
          listenFor: const Duration(seconds: 60),
          cancelOnError: true,
        ),
      );
      return result;
    } catch (e) {
      debugPrint('Voice input failed: $e');
      return VoiceStart.unavailable;
    }
  }

  Future<void> stop() async {
    try {
      await _stt.stop();
    } catch (_) {}
  }

  void dispose() {
    _onDone = null;
    if (_stt.isListening) _stt.cancel();
  }
}
