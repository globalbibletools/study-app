import 'package:flutter_test/flutter_test.dart';
import 'package:gbt/domains/audio/audio_service.dart';
import 'package:gbt/domains/resources/download_service.dart';
import 'package:gbt/domains/resources/resource_query_service.dart';
import 'package:gbt/domains/resources/resource_service.dart';
import 'package:gbt/services/service_locator.dart';

import '../../fixtures/fake_resource_query_service.dart';
import '../../fixtures/fake_resource_service.dart';

class _FakeDownloadService implements DownloadService {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

Resource _audioResource(String id) {
  return Resource(id: id, type: ResourceType.audio, resourceName: id);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    await getIt.reset();
    getIt.registerSingleton<ResourceQueryService>(
      FakeResourceQueryService(
        resources: [
          _audioResource('OT/reader'),
          _audioResource('OT/other'),
          _audioResource('NT/reader'),
          _audioResource('OT/reader/Gen'),
        ],
      ),
    );
    getIt.registerSingleton<ResourceService>(FakeResourceService());
    getIt.registerSingleton<DownloadService>(_FakeDownloadService());
  });

  tearDown(() async {
    await getIt.reset();
  });

  test('loads speakers through the resource repository', () async {
    final speakers = await AudioService().getSpeakers(Testament.ot);

    expect(speakers.map((resource) => resource.id), ['OT/reader', 'OT/other']);
  });
}
