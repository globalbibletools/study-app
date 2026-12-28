import 'package:flutter/foundation.dart';
import 'package:gbt/common/reference.dart';

enum AnchorEnd { start, end }

@immutable
class Anchor {
  const Anchor(this.ref, this.end);

  const Anchor.top() : ref = null, end = AnchorEnd.start;
  const Anchor.bottom() : ref = null, end = AnchorEnd.end;

  final Reference? ref;
  final AnchorEnd end;

  bool get isTop => ref == null && end == AnchorEnd.start;
  bool get isBottom => ref == null && end == AnchorEnd.end;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is Anchor &&
          runtimeType == other.runtimeType &&
          ref == other.ref &&
          end == other.end;

  @override
  int get hashCode => Object.hash(ref, end);

  @override
  String toString() {
    if (ref == null) return isTop ? 'Anchor.top' : 'Anchor.bottom';
    return 'Anchor(${ref!.bookId}:${ref!.chapter}:${ref!.verse}, $end)';
  }
}

@immutable
class SyncPosition {
  SyncPosition(this.from, this.to, double t) : t = t.clamp(0.0, 1.0);

  final Anchor from;
  final Anchor to;
  final double t;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is SyncPosition &&
          runtimeType == other.runtimeType &&
          from == other.from &&
          to == other.to &&
          t == other.t;

  @override
  int get hashCode => Object.hash(from, to, t);

  @override
  String toString() => 'SyncPosition($from -> $to @ ${t.toStringAsFixed(4)})';
}

/// A position change pushed through [ReaderScrollSync.positionListenable].
///
/// Carries the flags describing how the change was produced so followers can
/// align without reading any other state.
@immutable
class ReaderPositionUpdate {
  const ReaderPositionUpdate({
    required this.position,
    required this.displayReference,
    required this.animated,
    required this.isSeek,
  });

  final SyncPosition position;
  final Reference? displayReference;
  final bool animated;
  final bool isSeek;
}

abstract interface class ReaderScrollSync {
  ValueListenable<ReaderPositionUpdate?> get positionListenable;

  bool isSourceActive(Object source);

  void setActiveSource(Object source);

  void clearActiveSource();

  void reportPosition(
    Object panelId,
    SyncPosition position, {
    Reference? display,
  });
}
