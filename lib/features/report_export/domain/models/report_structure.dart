import 'dart:convert';

import 'report_document.dart';

/// The order and headings of a report's sections, kept as data (a JSON file) instead of code.
///
/// It only reorders and renames the sections the inspection tree already produces; each section keeps its own key,
/// so everything the generators do for a section (colours, layout, the property details block) stays as it is.
/// A section the structure does not list is kept, after the listed ones in its own order, so a missing entry can
/// never drop what the surveyor recorded.
class ReportStructure {
  const ReportStructure({required this.sections, this.version = 1});

  factory ReportStructure.fromJson(Map<String, dynamic> json) => ReportStructure(
        version: (json['version'] as num?)?.toInt() ?? 1,
        sections: [
          for (final s in (json['sections'] as List<dynamic>? ?? const []))
            ReportStructureSection(
              key: (s as Map<String, dynamic>)['key'] as String,
              title: (s['title'] as String?)?.trim().isEmpty ?? true ? null : (s['title'] as String).trim(),
            ),
        ],
      );

  factory ReportStructure.parse(String source) =>
      ReportStructure.fromJson(jsonDecode(source) as Map<String, dynamic>);

  final int version;
  final List<ReportStructureSection> sections;

  static String _norm(String key) => key.trim().toUpperCase();

  /// [input] in this structure's order and with its headings.
  List<ReportSection> apply(List<ReportSection> input) {
    final byKey = <String, ReportSection>{};
    for (final s in input) {
      byKey.putIfAbsent(_norm(s.key), () => s);
    }
    final used = <String>{};
    final out = <ReportSection>[];
    for (final entry in sections) {
      final key = _norm(entry.key);
      final section = byKey[key];
      if (section == null || !used.add(key)) continue;
      out.add(entry.title == null ? section : _renamed(section, entry.title!));
    }
    for (final s in input) {
      if (!used.contains(_norm(s.key))) out.add(s);
    }
    return [
      for (var i = 0; i < out.length; i++) _numbered(out[i], i),
    ];
  }

  ReportSection _renamed(ReportSection s, String title) => ReportSection(
        key: s.key,
        title: title,
        description: s.description,
        screens: s.screens,
        displayOrder: s.displayOrder,
      );

  ReportSection _numbered(ReportSection s, int order) => ReportSection(
        key: s.key,
        title: s.title,
        description: s.description,
        screens: s.screens,
        displayOrder: order,
      );
}

class ReportStructureSection {
  const ReportStructureSection({required this.key, this.title});

  /// The tree section's key (A, D, E ...).
  final String key;

  /// The heading to print instead of the tree's own; null keeps it.
  final String? title;
}
