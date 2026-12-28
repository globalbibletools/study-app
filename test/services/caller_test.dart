import 'package:flutter_test/flutter_test.dart';
import 'package:gbt/services/logging/caller.dart';

Caller _callWithSkip() => Caller.current(skip: 1);

Caller _callWithIgnoredPath() =>
    Caller.current(ignorePaths: const ['caller_test.dart']);

void main() {
  group('Caller.current', () {
    test('derives filename and scope from the caller', () {
      final caller = Caller.current();
      expect(caller.filename, 'caller_test.dart');
      expect(caller.scope, contains('main.<anonymous closure>'));
    });

    test('skips the requested number of frames', () {
      final caller = _callWithSkip();
      expect(caller.filename, 'caller_test.dart');
      expect(caller.scope, isNot(contains('_callWithSkip')));
    });

    test('skips frames whose path matches an ignored path', () {
      final caller = _callWithIgnoredPath();
      expect(caller.filename, isNot('caller_test.dart'));
    });
  });
}
