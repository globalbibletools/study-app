import 'package:flutter_test/flutter_test.dart';
import 'package:gbt/common/reference.dart';
import 'package:gbt/domains/bible_core/audio_query_service.dart';
import 'package:gbt/domains/resources/resource.dart';
import 'package:gbt/domains/bible_core/bible_navigation.dart';
import 'package:gbt/features/audio_player/audio_player_view_model.dart';
import 'package:gbt/services/service_locator.dart';

class _FakeAudioQueryService extends Fake implements AudioQueryService {
  int speakerRequests = 0;
  final List<({String source, int bookId, int chapter})> chapterRequests = [];
  final Map<Testament, List<Resource>> speakersByTestament = {};
  final List<AudioChapter> chapterResponses = [];

  @override
  Future<Map<Testament, List<Resource>>> getSpeakers() async {
    speakerRequests++;
    return speakersByTestament;
  }

  @override
  Future<AudioChapter> getChapter(
    String source,
    int bookId,
    int chapter,
  ) async {
    chapterRequests.add((source: source, bookId: bookId, chapter: chapter));
    if (chapterResponses.isEmpty) {
      throw AudioMissingException(source, bookId, chapter);
    }
    return chapterResponses.removeAt(0);
  }
}

Resource _speaker(String id, String name) {
  return Resource(id: id, type: ResourceType.audio, resourceName: name);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late _FakeAudioQueryService audioQueryService;
  AudioPlayerViewModel? viewModel;

  setUp(() async {
    await getIt.reset();
    getIt.registerSingleton<BibleNavigation>(
      BibleNavigation.withCounts({(1, 1): 5}),
    );
    audioQueryService = _FakeAudioQueryService();
    getIt.registerSingleton<AudioQueryService>(audioQueryService);
    viewModel = null;
  });

  tearDown(() async {
    await viewModel?.dispose();
    await getIt.reset();
    viewModel = null;
  });

  Future<AudioPlayerViewModel> createViewModel() async {
    final created = AudioPlayerViewModel();
    viewModel = created;
    await pumpEventQueue();
    return created;
  }

  test('loads speakers on initialization and chapter on open', () async {
    audioQueryService.speakersByTestament[Testament.ot] = [
      _speaker('OT/RDB', 'Reader'),
    ];
    final viewModel = await createViewModel();

    await viewModel.openAt(const Reference(bookId: 1, chapter: 1, verse: 2));

    expect(audioQueryService.speakerRequests, 1);
    expect(audioQueryService.chapterRequests, [
      (source: 'RDB', bookId: 1, chapter: 1),
    ]);
    expect(viewModel.error, isA<AudioFileMissingError>());
    expect(viewModel.speakers[Testament.ot]!.map((s) => s.id), ['OT/RDB']);
    expect(
      viewModel.error!.reference,
      const Reference(bookId: 1, chapter: 1, verse: 2),
    );

    await viewModel.close();

    expect(viewModel.reference.value, isNull);
    expect(viewModel.error, isNull);
  });

  test('reloads chapter when source changes', () async {
    audioQueryService.speakersByTestament[Testament.ot] = [
      _speaker('OT/RDB', 'Reader'),
      _speaker('OT/OTHER', 'Other'),
    ];
    final viewModel = await createViewModel();

    await viewModel.openAt(const Reference(bookId: 1, chapter: 1, verse: 1));
    expect(audioQueryService.chapterRequests, [
      (source: 'RDB', bookId: 1, chapter: 1),
    ]);

    await viewModel.changeSource('OTHER');

    expect(audioQueryService.chapterRequests, [
      (source: 'RDB', bookId: 1, chapter: 1),
      (source: 'OTHER', bookId: 1, chapter: 1),
    ]);
    expect(viewModel.audioSource.ot, 'OTHER');
    expect(viewModel.speakers[Testament.ot]!.map((s) => s.id), [
      'OT/RDB',
      'OT/OTHER',
    ]);
  });

  test('loads speakers once and reuses them across books', () async {
    audioQueryService.speakersByTestament[Testament.ot] = [
      _speaker('OT/RDB', 'Reader'),
    ];
    audioQueryService.speakersByTestament[Testament.nt] = [
      _speaker('NT/TK', 'Greek'),
    ];
    final viewModel = await createViewModel();

    await viewModel.openAt(const Reference(bookId: 1, chapter: 1, verse: 1));
    await viewModel.jumpTo(const Reference(bookId: 40, chapter: 1, verse: 1));

    expect(audioQueryService.speakerRequests, 1);
    expect(audioQueryService.chapterRequests, [
      (source: 'RDB', bookId: 1, chapter: 1),
      (source: 'TK', bookId: 40, chapter: 1),
    ]);
    expect(viewModel.speakers[Testament.nt]!.map((s) => s.id), ['NT/TK']);
    expect(
      viewModel.error?.reference,
      const Reference(bookId: 40, chapter: 1, verse: 1),
    );
  });

  test('source setting updates only the matching testament', () {
    const setting = SourceSetting(ot: 'RDB', nt: 'TK');
    expect(setting.forTestament(Testament.ot), 'RDB');
    expect(setting.withTestament(Testament.nt, 'SRGNT').nt, 'SRGNT');
    expect(setting.withTestament(Testament.ot, 'OTHER').ot, 'OTHER');
  });
}
