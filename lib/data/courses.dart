import 'dart:convert';

import 'package:flutter/services.dart';

import '../chess/course.dart';
import '../chess/pgn.dart';

Course buildCourse(Map<String, dynamic> meta, String pgn) => Course(
  id: meta['id'] as String,
  title: meta['title'] as String,
  playsWhite: meta['side'] == 'white',
  level: meta['level'] as String,
  summary: meta['summary'] as String,
  intro: meta['intro'] as String,
  essentialCount: meta['essentialCount'] as int,
  lines: parseLines(pgn),
);

Future<List<Course>> loadCourses(AssetBundle bundle) async {
  final index = jsonDecode(
    await bundle.loadString('assets/courses/index.json'),
  ) as List<dynamic>;
  return [
    for (final meta in index.cast<Map<String, dynamic>>())
      buildCourse(
        meta,
        await bundle.loadString('assets/courses/${meta['id']}.pgn'),
      ),
  ];
}
