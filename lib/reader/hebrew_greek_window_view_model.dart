import 'package:gbt/common/word.dart';
import 'package:gbt/reader/chapter_window_view_model.dart';
import 'package:gbt/services/hebrew_greek/database.dart';

class HebrewGreekWindowViewModel
    extends ChapterWindowViewModel<List<HebrewGreekWord>> {
  HebrewGreekWindowViewModel({
    required HebrewGreekDatabase database,
    required super.bibleNavigation,
    required super.initialReference,
    super.initialFraction = 0,
    super.windowRadius = 2,
  }) : super(
         load: (key) => database.getChapter(key.bookId, key.chapter),
         initialSourceId: hebrewGreekSourceId,
       );

  static const hebrewGreekSourceId = 'hebrew_greek';
}
