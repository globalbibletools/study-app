import 'dart:ui' show TextDirection;

import 'package:gbt/domains/resources/resource_language.dart';

extension ResourceLanguageTextDirectionX on ResourceLanguageTextDirection {
  TextDirection get toTextDirection => switch (this) {
    ResourceLanguageTextDirection.ltr => TextDirection.ltr,
    ResourceLanguageTextDirection.rtl => TextDirection.rtl,
  };
}
