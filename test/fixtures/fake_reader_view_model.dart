import 'package:flutter_test/flutter_test.dart';
import 'package:gbt/common/reference.dart';
import 'package:gbt/reader/reader_view_model.dart';

class FakeReaderViewModel extends Fake implements ReaderViewModel {
  final navigatedReferences = <Reference>[];

  @override
  void navigateTo(Reference ref, {bool animated = false, bool hard = true}) {
    navigatedReferences.add(ref);
  }
}
