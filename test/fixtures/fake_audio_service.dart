import 'package:flutter_test/flutter_test.dart';
import 'package:gbt/domains/audio/audio_service.dart';

class FakeAudioService extends Fake implements AudioService {
  @override
  void addResourceChangeListener(AudioResourceChangeListener listener) {}

  @override
  void removeResourceChangeListener(AudioResourceChangeListener listener) {}
}
