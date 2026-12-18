import 'package:flutter/services.dart';
import 'package:speech_to_text/speech_to_text.dart';

import '../../domain/services/voice_input_service.dart';

/// [VoiceInputService] adapter backed by `package:speech_to_text`.
class SpeechToTextVoiceInputService implements VoiceInputService {
  SpeechToTextVoiceInputService({SpeechToText? speechToText})
      : _speech = speechToText ?? SpeechToText();

  final SpeechToText _speech;
  bool _initialized = false;
  String? _preferredLocaleId;

  @override
  bool get isListening => _speech.isListening;

  @override
  Future<bool> initialize() async {
    if (_initialized) return true;
    try {
      final available = await _speech.initialize();
      if (!available) return false;
      _initialized = true;
      await _resolveSpanishLocale();
      return true;
    } on PlatformException {
      return false;
    } catch (_) {
      return false;
    }
  }

  Future<void> _resolveSpanishLocale() async {
    try {
      final locales = await _speech.locales();
      if (locales.isEmpty) return;

      for (final target in const ['es_VE', 'es-VE', 'es_ES', 'es-ES']) {
        for (final locale in locales) {
          if (locale.localeId.toLowerCase() == target.toLowerCase()) {
            _preferredLocaleId = locale.localeId;
            return;
          }
        }
      }
      for (final locale in locales) {
        if (locale.localeId.toLowerCase().startsWith('es')) {
          _preferredLocaleId = locale.localeId;
          return;
        }
      }
    } catch (_) {
      // Fall back to system default locale if locale enumeration fails.
    }
  }

  @override
  Future<void> startListening({
    required void Function(String recognizedText, bool isFinal) onResult,
    void Function(String message)? onError,
    void Function()? onDone,
  }) async {
    final ready = await initialize();
    if (!ready) {
      onError?.call(
        'El dictado por voz no está disponible o el permiso de micrófono fue denegado.',
      );
      onDone?.call();
      return;
    }

    try {
      await _speech.listen(
        listenOptions: SpeechListenOptions(
          localeId: _preferredLocaleId ?? 'es_VE',
          listenMode: ListenMode.dictation,
          partialResults: true,
          cancelOnError: true,
        ),
        onResult: (result) {
          onResult(result.recognizedWords, result.finalResult);
          if (result.finalResult) {
            onDone?.call();
          }
        },
      );
    } on PlatformException catch (e) {
      onError?.call(e.message ?? 'No se pudo iniciar el micrófono.');
      onDone?.call();
    } catch (_) {
      onError?.call('No se pudo iniciar el dictado por voz.');
      onDone?.call();
    }
  }

  @override
  Future<void> stopListening() async {
    try {
      if (_speech.isListening) {
        await _speech.stop();
      }
    } catch (_) {}
  }

  @override
  Future<void> cancel() async {
    try {
      await _speech.cancel();
    } catch (_) {}
  }
}
