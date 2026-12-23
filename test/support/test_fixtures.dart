import 'dart:convert';
import 'dart:io';

import 'package:chisa/data/remote/hanime_selectors.dart';

String fixture(String name) => File('test/fixtures/$name').readAsStringSync();

HanimeSelectors loadTestSelectors() {
  final source = File('assets/config/hanime_selectors.json').readAsStringSync();
  final decoded = jsonDecode(source) as Map<String, dynamic>;
  return HanimeSelectors.fromJson(decoded);
}
