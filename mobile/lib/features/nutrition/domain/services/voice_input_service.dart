import 'dart:async';

/// Domain port for speech-to-text voice input.
abstract interface class VoiceInputService {
  bool get isListening;

  Future<bool> initialize();

  Future<void> startListening({
    required void Function(String recognizedText, bool isFinal) onResult,
    void Function(String message)? onError,
    void Function()? onDone,
  });

  Future<void> stopListening();

  Future<void> cancel();
}
