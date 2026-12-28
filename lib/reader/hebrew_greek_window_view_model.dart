import 'package:gbt/common/word.dart';
import 'package:gbt/reader/chapter_window_view_model.dart';
import 'package:gbt/services/hebrew_greek/database.dart';
import 'package:gbt/services/service_locator.dart';

class HebrewGreekWindowViewModel
    extends ChapterWindowViewModel<List<HebrewGreekWord>> {
  HebrewGreekWindowViewModel({
    required super.initialReference,
    super.evictionRadius = 3,
  }) : super(sourceId: hebrewGreekSourceId);

  final _database = getIt<HebrewGreekDatabase>();

  @override
  Future<List<HebrewGreekWord>> loadChapter(ChapterWindowKey key) =>
      _database.getChapter(key.bookId, key.chapter);

  static const hebrewGreekSourceId = 'hebrew_greek';
}
