import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:gbt/design/components/windowed_list.dart';
import 'package:material_ui/material_ui.dart';

typedef _Request = ({int? cursor, int limit, WindowedListDirection direction});

WindowedListPage<int> _page(
  List<int> all, {
  required int? cursor,
  required int limit,
  required WindowedListDirection direction,
}) {
  final total = all.length;
  final int start;
  final int end;
  if (direction == WindowedListDirection.backward) {
    end = (cursor ?? total).clamp(0, total);
    start = math.max(0, end - limit);
  } else {
    start = (cursor ?? 0).clamp(0, total);
    end = math.min(start + limit, total);
  }
  return WindowedListPage<int>(
    items: start >= end ? const [] : List.unmodifiable(all.sublist(start, end)),
    previousCursor: start > 0 ? start : null,
    nextCursor: end < total ? end : null,
    totalCount: total,
  );
}

WindowedListLoader<int> _loader(List<int> all, {List<_Request>? requests}) {
  return ({
    required int? cursor,
    required int limit,
    required WindowedListDirection direction,
  }) async {
    requests?.add((cursor: cursor, limit: limit, direction: direction));
    return _page(all, cursor: cursor, limit: limit, direction: direction);
  };
}

Widget _wrap(Widget child) {
  return MaterialApp(home: Scaffold(body: child));
}

void main() {
  testWidgets('renders header and flattened page items', (tester) async {
    var calls = 0;
    Future<WindowedListPage<int>> loader({
      required int? cursor,
      required int limit,
      required WindowedListDirection direction,
    }) async {
      calls++;
      return _page(
        [1, 2, 3],
        cursor: cursor,
        limit: limit,
        direction: direction,
      );
    }

    await tester.pumpWidget(
      _wrap(
        WindowedListView<int>(
          loader: loader,
          itemKey: (item) => ValueKey(item),
          headerBuilder: (context, total) => Text('total $total'),
          itemBuilder: (context, item) => Text('item $item'),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(calls, 1);
    expect(find.text('total 3'), findsOneWidget);
    expect(find.text('item 1'), findsOneWidget);
    expect(find.text('item 2'), findsOneWidget);
    expect(find.text('item 3'), findsOneWidget);
  });

  testWidgets('pages forward and backward around the visible window', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(400, 300);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    final requests = <_Request>[];
    final loader = _loader([
      for (var i = 1; i <= 30; i++) i,
    ], requests: requests);

    await tester.pumpWidget(
      _wrap(
        WindowedListView<int>(
          loader: loader,
          pageSize: 5,
          itemKey: (item) => ValueKey(item),
          itemBuilder: (context, item) =>
              SizedBox(height: 60, child: Text('item $item')),
        ),
      ),
    );
    await tester.pumpAndSettle();

    ScrollPosition position() =>
        tester.state<ScrollableState>(find.byType(Scrollable).first).position;
    for (var i = 0; i < 5; i++) {
      position().jumpTo(position().maxScrollExtent);
      await tester.pumpAndSettle();
    }
    expect(
      requests
          .where((r) => r.direction == WindowedListDirection.forward)
          .map((r) => r.cursor),
      containsAll([null, 5, 10, 15]),
    );

    for (var i = 0; i < 5; i++) {
      position().jumpTo(0);
      await tester.pumpAndSettle();
    }
    expect(
      requests.where((r) => r.direction == WindowedListDirection.backward),
      isNotEmpty,
    );
  });

  testWidgets('reloads the current window when loader changes and keeps top', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(400, 300);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    final all = [for (var i = 1; i <= 20; i++) i];
    final firstRequests = <_Request>[];
    final secondRequests = <_Request>[];
    final firstLoader = _loader(all, requests: firstRequests);
    final secondLoader = _loader(all, requests: secondRequests);

    Widget build(WindowedListLoader<int> loader) {
      return _wrap(
        WindowedListView<int>(
          loader: loader,
          pageSize: 5,
          itemKey: (item) => ValueKey(item),
          itemBuilder: (context, item) =>
              SizedBox(height: 60, child: Text('item $item')),
        ),
      );
    }

    await tester.pumpWidget(build(firstLoader));
    await tester.pumpAndSettle();
    final position = tester
        .state<ScrollableState>(find.byType(Scrollable).first)
        .position;
    for (var i = 0; i < 3; i++) {
      position.jumpTo(position.maxScrollExtent);
      await tester.pumpAndSettle();
    }

    final listTop = tester.getTopLeft(find.byType(ListView)).dy;
    position.jumpTo(position.pixels - 10);
    await tester.pumpAndSettle();

    Element? anchorElement;
    for (final element in find.textContaining('item ').evaluate()) {
      final box = element.renderObject! as RenderBox;
      final top = box.localToGlobal(Offset.zero).dy;
      final bottom = top + box.size.height;
      if (top <= listTop && bottom > listTop) {
        anchorElement = element;
        break;
      }
    }
    expect(anchorElement, isNotNull);
    final anchorText = (anchorElement!.widget as Text).data!;
    expect(
      (anchorElement.renderObject! as RenderBox).localToGlobal(Offset.zero).dy,
      lessThan(listTop),
    );

    await tester.pumpWidget(build(secondLoader));
    await tester.pumpAndSettle();

    expect(secondRequests, isNotEmpty);
    expect(find.text(anchorText), findsOneWidget);
    final topAfter = tester.getTopLeft(find.text(anchorText)).dy;
    expect(topAfter, closeTo(listTop, 1.0));
  });

  testWidgets('reports errors and scroll callbacks', (tester) async {
    Object? reported;
    var scrolled = 0;
    Future<WindowedListPage<int>> loader({
      required int? cursor,
      required int limit,
      required WindowedListDirection direction,
    }) async => throw StateError('load failed');

    await tester.pumpWidget(
      _wrap(
        WindowedListView<int>(
          loader: loader,
          itemKey: (item) => ValueKey(item),
          itemBuilder: (context, item) => Text('item $item'),
          onScrolled: () => scrolled++,
          onError: (error, stackTrace) => reported = error,
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(reported, isA<StateError>());

    await tester.pumpWidget(
      _wrap(
        WindowedListView<int>(
          loader: _loader([for (var i = 1; i <= 30; i++) i]),
          pageSize: 5,
          itemKey: (item) => ValueKey(item),
          itemBuilder: (context, item) =>
              SizedBox(height: 60, child: Text('item $item')),
          onScrolled: () => scrolled++,
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.drag(find.byType(ListView), const Offset(0, -100));
    await tester.pump();
    expect(scrolled, greaterThan(0));
  });
}
