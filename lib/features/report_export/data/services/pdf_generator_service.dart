import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart' show compute, visibleForTesting;
import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../../../../core/utils/logger.dart';
import '../../../property_valuation/domain/valuation_matrix.dart';
import '../../domain/models/export_config.dart';
import '../../domain/models/report_document.dart';
import 'client_paragraph_rules.dart';
import 'pdf_shared_utils.dart';
import 'report_image.dart';

// ═══════════════════════════════════════════════════════════════════════
//  C1 FIX — Image compression constants
//
//  Photos displayed at 230×180 PDF points are resized to 2× (retina)
//  before embedding.  A 2048×2048 photo decoded as-is consumes ~16 MB
//  of raw bitmap inside the pdf library.  At 460×360 it's ~660 KB — a
//  24× reduction that prevents OOM on mid-range Android devices.
// ═══════════════════════════════════════════════════════════════════════
const _photoTargetWidth = 460;
const _photoTargetHeight = 360;
// Three times the 120 x 50 pt signature box, so the ink stays sharp.
const _sigTargetWidth = 720;
const _sigTargetHeight = 300;

/// Maximum images to decompress concurrently during pre-loading.
const _imageBatchSize = 5;

// ═══════════════════════════════════════════════════════════════════════
//  C2 FIX — Isolate-safe payload + top-level build function
//
//  pw.Document captures Dart closures (MultiPage.build, Page.build)
//  which makes the object non-transferable across isolate boundaries.
//  Instead of trying to send the Document, we send all *data* to the
//  isolate and construct the entire Document + call save() there.
// ═══════════════════════════════════════════════════════════════════════

/// Isolate-transferable bundle of everything needed to build a PDF.
///
/// All fields are primitives, typed data, or plain Dart data classes
/// whose fields are themselves transferable via [SendPort.send].
class _PdfBuildPayload {
  const _PdfBuildPayload({
    required this.document,
    required this.config,
    required this.imageCache,
    required this.fontData,
  });

  final ReportDocument document;
  final ExportConfig config;
  final Map<String, Uint8List> imageCache;
  final PdfFontDataBundle fontData;
}

/// Top-level function for [compute] — builds the entire PDF off the
/// main thread and returns the raw PDF bytes.
///
/// This eliminates the ANR risk from [pw.Document.save], which performs
/// CPU-intensive layout + serialization that can take 2–10+ seconds for
/// large reports.
Future<Uint8List> _buildPdfIsolate(_PdfBuildPayload payload) async {
  // Reconstruct pw.Font objects from raw TTF bytes inside the isolate.
  final fonts = payload.fontData.toFontBundle();

  // Create a renderer with all data pre-loaded.
  final service = PdfGeneratorService(payload.config);
  service._fonts = fonts;
  service._imageCache = payload.imageCache;

  return service._buildPdfBytes(payload.document);
}

/// Generates a styled PDF from a [ReportDocument].
class PdfGeneratorService {
  PdfGeneratorService(this._config);

  final ExportConfig _config;
  static const String _mergedSubheadingPrefix = '[[SUBHEADING]] ';
  static const double _astParagraphGap = 10;
  late PdfFontBundle _fonts;

  /// Pre-loaded image bytes keyed by file path.
  Map<String, Uint8List> _imageCache = {};

  /// Sanitises text for PDF rendering.  Delegates to the shared
  /// [PdfSharedUtils.sanitize] (L2 fix: single source of truth).
  @visibleForTesting
  static String sanitize(String text) => PdfSharedUtils.sanitize(text);

  void Function(ExportProgress)? onProgress;

  List<pw.Widget> _phraseParagraphWidgets(
    List<String> phrases, {
    String? sectionKey,
    String? screenTitle,
    bool dedupe = true,
    bool subLabels = false,
    bool dashLabels = false,
    PdfColor? ratingBar,
  }) {
    final widgets = <pw.Widget>[];

    // A sub-heading is only added once text follows it.
    pw.Widget? pendingSubheading;
    final seen = <String>{};
    for (final raw in phrases) {
      final phrase = _normalizeRenderedPhrase(_rewriteFieldLikePhrase(
        raw.trim(),
        sectionKey: sectionKey,
        screenTitle: screenTitle,
      ));
      if (phrase.isEmpty) continue;

      final dedupeKey = phrase
          .toLowerCase()
          .replaceAll(RegExp(r'\s+'), ' ')
          .replaceAll(RegExp(r'[^\w\s]'), '')
          .trim();
      if (dedupeKey.isEmpty) continue;
      if (dedupe && seen.contains(dedupeKey) && !isRecommendedPriorityLine(phrase)) continue;
      seen.add(dedupeKey);

      final isSubheading = phrase.startsWith(_mergedSubheadingPrefix);
      if (isSubheading) {
        final text = phrase.substring(_mergedSubheadingPrefix.length).trim();
        if (text.isEmpty) continue;
        pendingSubheading = pw.Padding(
          padding: const pw.EdgeInsets.fromLTRB(8, 6, 8, 2),
          child: pw.Text(
            sanitize(text),
            style: pw.TextStyle(
              fontSize: 10.5,
              lineSpacing: 2.0,
              fontWeight: pw.FontWeight.bold,
              color: PdfSharedUtils.headerDark,
            ),
          ),
        );
        continue;
      }

      if (pendingSubheading != null) {
        widgets.add(pendingSubheading);
        pendingSubheading = null;
      }

      final bodyStyle = pw.TextStyle(
        fontSize: 11,
        lineSpacing: 2.5,
        font: _fonts.base,
        fontFallback: _fonts.fallback,
      );
      final isRating = PdfSharedUtils.conditionRatingLine.hasMatch(phrase);
      if (isRating && ratingBar != null) {
        widgets.add(_sideBar(
          ratingBar,
          pw.Text(
            sanitize(phrase),
            style: bodyStyle.copyWith(
              font: _fonts.bold,
              fontWeight: pw.FontWeight.bold,
            ),
          ),
        ));
        widgets.add(pw.SizedBox(height: 6));
        continue;
      }
      widgets.add(
        pw.Padding(
          padding: const pw.EdgeInsets.fromLTRB(8, 2, 8, 6),
          child: isRating
              ? pw.Text(
                  sanitize(phrase),
                  style: bodyStyle.copyWith(
                    font: _fonts.bold,
                    fontWeight: pw.FontWeight.bold,
                  ),
                )
              : pw.RichText(
                  text: _boldSectionLetterSpans(
                    sanitize(phrase),
                    bodyStyle,
                    subLabels: subLabels,
                    dashLabels: dashLabels,
                  ),
                ),
        ),
      );
    }
    return widgets;
  }

  static bool _opensWithRating(List<String> phrases) =>
      phrases.isNotEmpty &&
      PdfSharedUtils.conditionRatingLine.hasMatch(phrases.first.trim());

  /// The section's colour bar beside an element heading or its rating. Its text
  /// lines up with the paragraphs below.
  pw.Widget _sideBar(PdfColor color, pw.Widget child) => pw.Container(
        width: double.infinity,
        padding: const pw.EdgeInsets.only(left: 8, top: 2, right: 8, bottom: 2),
        decoration: pw.BoxDecoration(
          border: pw.Border(left: pw.BorderSide(color: color, width: 3)),
        ),
        child: child,
      );

  /// Bolds "I1"-"I5" section-reference tokens (e.g. "see section I3",
  /// "Section I2 - Guarantees") so capital I is visually distinguishable
  /// from the digit 1 in the report's sans-serif body font, where a bare
  /// "I" and "1" render as near-identical vertical strokes at body-text
  /// size.
  /// Also bolds the legal reference that the client PDF prints in bold.
  static final RegExp _sectionLetterRefPattern =
      RegExp(r'\bI[1-5]\b|Control of Asbestos Regulations 2012');

  pw.TextSpan _boldSectionLetterSpans(
    String text,
    pw.TextStyle baseStyle, {
    bool subLabels = false,
    bool dashLabels = false,
  }) {
    final ranges = <({int start, int end})>[
      if (subLabels)
        ...PdfSharedUtils.subLabelRanges(text, dashLabels: dashLabels),
      for (final match in _sectionLetterRefPattern.allMatches(text))
        (start: match.start, end: match.end),
    ]..sort((a, b) => a.start.compareTo(b.start));
    if (ranges.isEmpty) {
      return pw.TextSpan(text: text, style: baseStyle);
    }
    final boldStyle = baseStyle.copyWith(
      fontWeight: pw.FontWeight.bold,
      font: _fonts.bold,
    );
    final children = <pw.TextSpan>[];
    var cursor = 0;
    for (final range in ranges) {
      if (range.end <= cursor) continue;
      if (range.start > cursor) {
        children.add(pw.TextSpan(
          text: text.substring(cursor, range.start),
          style: baseStyle,
        ));
        cursor = range.start;
      }
      children.add(
        pw.TextSpan(text: text.substring(cursor, range.end), style: boldStyle),
      );
      cursor = range.end;
    }
    if (cursor < text.length) {
      children.add(pw.TextSpan(text: text.substring(cursor), style: baseStyle));
    }
    return pw.TextSpan(children: children);
  }

  /// Final punctuation cleanup before rendering:
  /// - collapse duplicated full stops ("..", "...") at sentence end
  /// - collapse duplicated terminal punctuation variants ("!!", "??", ".?")
  String _normalizeRenderedPhrase(String phrase) {
    var v = phrase.trim();
    if (v.isEmpty) return '';
    if (RegExp(
      r'^(ceilings repair|walls and partitions repair|floors repair|repair)\.?$',
      caseSensitive: false,
    ).hasMatch(v)) {
      return '';
    }
    v = v.replaceAll(
      RegExp(r'\bbuilt of\s+mm\s+', caseSensitive: false),
      'built of ',
    );
    v = v.replaceAll(
      RegExp(
        r'No repair is currently needed\.\s*The property must be maintained in the normal way\.\s*(?=To reduce this hazard)',
        caseSensitive: false,
      ),
      '',
    );
    v = v.replaceAll(
      RegExp(r'outer faces of the chimney stack is', caseSensitive: false),
      'outer faces of the chimney stack are',
    );
    v = v.replaceAll(
      RegExp(r'window\(s\)\s+were', caseSensitive: false),
      'window(s) was',
    );
    v = v.replaceAll(
      RegExp(r'door\(s\)\s+were', caseSensitive: false),
      'door(s) was',
    );
    v = v.replaceAll(
      RegExp(
        r'the opening in the walls in which they are fitted are',
        caseSensitive: false,
      ),
      'the opening in the walls in which it is fitted is',
    );
    v = v.replaceAll(
      RegExp(r'security offered by the door\(s\) are', caseSensitive: false),
      'security offered by the door(s) is',
    );
    v = v.replaceAllMapped(
      RegExp(r'\s+([,.;:!?])'),
      (match) => match.group(1) ?? '',
    );
    v = v.replaceAll(RegExp(r'\.{2,}(?=\s*$)'), '.');
    v = v.replaceAllMapped(
      RegExp(r'([.!?])[.!?]+(?=\s*$)'),
      (match) => match.group(1) ?? '',
    );
    return v.trim();
  }

  String _rewriteFieldLikePhrase(
    String phrase, {
    String? sectionKey,
    String? screenTitle,
  }) {
    final cleanedPhrase = phrase
        .replaceAll(RegExp(r'\bactv_[a-z_]+\s*:\s*', caseSensitive: false), '')
        .replaceAll(RegExp(r'\s{2,}'), ' ')
        .trim();
    final p = cleanedPhrase;
    if (p.isEmpty) return p;

    final existingForList = RegExp(
      r'^For\s+(.+?),\s+the following were noted:\s*(.+)$',
      caseSensitive: false,
    ).firstMatch(p);
    if (existingForList != null) {
      final subject = (existingForList.group(1) ?? '').trim();
      final body = (existingForList.group(2) ?? '').trim();
      final candidateItems = body
          .split(',')
          .map((e) => _trimTrailingPunctuation(e))
          .where((e) => e.isNotEmpty && e != '-')
          .toList();
      if (candidateItems.isEmpty) return p;
      final deduped = _dedupePhraseItems(candidateItems);
      if (_looksNarrativeChunk(body) || deduped.length <= 1) {
        return _trimTrailingPunctuation(body) + '.';
      }
      return _naturalListSentence(subject, deduped);
    }

    final key = (sectionKey ?? '').trim().toUpperCase();

    final issuesList = RegExp(
      r'^The following matters were identified in (.+?):\s*(.+)\.?$',
      caseSensitive: false,
    ).firstMatch(p);
    if (issuesList != null) {
      final heading = (issuesList.group(1) ?? '').trim();
      final rawBody = (issuesList.group(2) ?? '').trim();
      final parts = rawBody
          .split(',')
          .map((e) => e.trim())
          .where((e) => e.isNotEmpty)
          .map(_rewriteIssueRiskToken)
          .toList();
      if (parts.isNotEmpty) {
        final body = _trimTrailingPunctuation(parts.join(', '));
        return 'The following matters were identified in $heading: $body.';
      }
    }

    final remote =
        RegExp(r'^Remote:\s*(.+)$', caseSensitive: false).firstMatch(p);
    if (remote != null) {
      final v = (remote.group(1) ?? '').trim().toLowerCase();
      if (v == 'accessible') {
        return 'The local facilities include schools, shops and transport links and appear to be reasonably accessible from the property.';
      }
      if (v.isNotEmpty) {
        return 'Local facilities are recorded as $v for this property location.';
      }
    }

    final privateRoad =
        RegExp(r'^Status:\s*(yes|no)$', caseSensitive: false).firstMatch(p);
    if (privateRoad != null) {
      final v = (privateRoad.group(1) ?? '').trim().toLowerCase();
      return v == 'yes'
          ? 'The road outside the property is likely to be a private road and maintenance responsibility should be confirmed by your legal adviser.'
          : 'The road outside the property is not understood to be private.';
    }

    final prox =
        RegExp(r'^Proximity:\s*(.+)$', caseSensitive: false).firstMatch(p);
    if (prox != null) {
      final v = (prox.group(1) ?? '').trim().toLowerCase();
      if (v.isNotEmpty) {
        return 'The property is located close to $v, and associated operation may affect the enjoyment of the property, its saleability and value.';
      }
    }

    if (p.contains('Flooding:') && p.contains(',')) {
      final idx = p.toLowerCase().indexOf('flooding:');
      final nearby = p.substring(0, idx).trim();
      final flood = p.substring(idx + 'flooding:'.length).trim();
      if (nearby.isNotEmpty && flood.isNotEmpty) {
        return 'Local environmental factors include proximity to ${nearby.toLowerCase()}, with flooding risk recorded as ${flood.toLowerCase()}.';
      }
    }

    final buildingReg =
        RegExp(r'^Building Regulation:\s*(.+)$', caseSensitive: false)
            .firstMatch(p);
    if (buildingReg != null) {
      return 'Your legal adviser should confirm that the necessary building regulation approvals are in place for ${(buildingReg.group(1) ?? '').toLowerCase()}.';
    }

    final planPerm =
        RegExp(r'^Planning permission:\s*(.+)$', caseSensitive: false)
            .firstMatch(p);
    if (planPerm != null) {
      return 'Planning permission should be verified for ${(planPerm.group(1) ?? '').toLowerCase()}.';
    }

    final glazed = RegExp(r'^Glazed Sections:\s*(.+)$', caseSensitive: false)
        .firstMatch(p);
    if (glazed != null) {
      return 'Appropriate certification should be obtained for glazed sections including ${(glazed.group(1) ?? '').toLowerCase()}.';
    }

    if (key == 'E') {
      final polished = _polishSectionELabelValuePhrase(p);
      if (polished != null) return polished;
    }

    final allowListNarrative =
        key == 'D' || key == 'E' || key == 'F' || key == 'G' || key == 'H';
    if (allowListNarrative &&
        !p
            .toLowerCase()
            .startsWith('the following matters were identified in')) {
      final listLike = RegExp(r'^([^:]{2,80}):\s*(.+)$').firstMatch(p);
      if (listLike != null) {
        final heading = (listLike.group(1) ?? '').trim();
        final body = (listLike.group(2) ?? '').trim();
        final likelyRawList = body.contains(',') &&
            !body.contains(' It is ') &&
            !body.contains('.') &&
            body.length <= 220;
        if (likelyRawList) {
          final items = body
              .split(',')
              .map((e) => _trimTrailingPunctuation(e))
              .where((e) => e.isNotEmpty && e != '-')
              .toList();
          final compactItems = items
              .where((e) =>
                  e.split(RegExp(r'\s+')).where((w) => w.isNotEmpty).length <=
                  5)
              .toList();
          if (items.length >= 2 && compactItems.length == items.length) {
            final normalizedHeading = heading.toLowerCase();
            final normalizedScreen = (screenTitle ?? '').trim().toLowerCase();
            final subject = normalizedHeading == normalizedScreen ||
                    normalizedHeading == 'other'
                ? (screenTitle ?? heading).trim()
                : heading;
            final dedupedItems = _dedupePhraseItems(items);
            return _naturalListSentence(subject, dedupedItems);
          }
        }
      }
    }

    return p;
  }

  String? _polishSectionELabelValuePhrase(String phrase) {
    final p = phrase.trim();
    if (p.isEmpty) return null;

    final leadingLabel = RegExp(
      r'^(Flashing|Repair Type|Condition|Condition Rating|Roof type|Status|Type):\s*(.+)$',
      caseSensitive: false,
    ).firstMatch(p);
    if (leadingLabel != null) {
      final label = (leadingLabel.group(1) ?? '').trim();
      final body = (leadingLabel.group(2) ?? '').trim();
      // Only treat "It is"/"This" as the start of a NEW sentence when it
      // immediately follows a short raw value ("Condition: reasonable This
      // should be repaired" - the old dump style this was built for). A
      // capitalised "This" and a short lead-in are both required; without
      // them, an everyday lowercase "this" deep inside an already-complete
      // L2 sentence ("...has not been tested as part of this inspection")
      // would otherwise get a spurious period spliced in front of it.
      final split = RegExp(r'\b(It is|This)\b').firstMatch(body);
      if (split != null && split.start > 0 && split.start <= 40) {
        final first = _trimTrailingPunctuation(body.substring(0, split.start));
        final tail = body.substring(split.start).trim();
        if (first.isNotEmpty) {
          return '${_labelValueSentence(label, first)} $tail';
        }
      }
      final words =
          body.split(RegExp(r'\s+')).where((w) => w.isNotEmpty).length;
      if (words <= 8) return _labelValueSentence(label, body);
    }

    final conditionRating = RegExp(
      r'^Condition Rating:\s*([0-9]+)\s*(.*)$',
      caseSensitive: false,
    ).firstMatch(p);
    if (conditionRating != null) {
      final rating = (conditionRating.group(1) ?? '').trim();
      final tail = (conditionRating.group(2) ?? '').trim();
      if (tail.isEmpty) return 'Condition rating is $rating.';
      return 'Condition rating is $rating. $tail';
    }

    // Parse mixed "Label: Value" tokens even when they appear within a longer
    // phrase, and rewrite only those tokens.
    final inlinePairRegex = RegExp(
      r'(Flashing|Repair Type|Condition|Roof type|Status|Type|Made up of|Finishes|Projection Type|Sealing around windows|Security Offered|Door sealing condition):\s*([^:]+?)(?=(?:\s+[A-Za-z][A-Za-z /()\\-]+:)|$)',
      caseSensitive: false,
    );
    final inlineMatches = inlinePairRegex.allMatches(p).toList();
    if (inlineMatches.isNotEmpty) {
      final buf = StringBuffer();
      var last = 0;
      // A leading word or two immediately before the very first match (e.g.
      // "Repair" before "flashing:", "Poor chimney" before "condition:") is
      // the start of the SAME multi-word compound label the L2 rewrite uses
      // throughout ("Repair flashing:", "Poor chimney condition:"), not a
      // dangling legacy value that needs a sentence break inserted before
      // it. Only a short, capitalised lead-in gets folded into the label
      // this way; a genuine legacy "value Label:" run (lowercase-led, or
      // appearing after an earlier pair has already been emitted) still
      // gets the sentence-break treatment below.
      final leadInMatch = inlineMatches.first;
      final leadIn = p.substring(0, leadInMatch.start).trim();
      final isLabelContinuation = leadIn.isNotEmpty &&
          RegExp(r'^[A-Z][a-zA-Z]*(\s+[A-Za-z]+){0,2}$').hasMatch(leadIn);
      for (final m in inlineMatches) {
        if (m.start > last) {
          final prefix = p.substring(last, m.start).trim();
          if (prefix.isNotEmpty) {
            if (last == 0 && isLabelContinuation) {
              buf.write('$prefix ');
            } else {
              buf.write(prefix);
              // Whatever the prefix ends with, the next label must not be
              // glued straight onto it ("...tiles.Condition:") - a
              // complete sentence just needs the separating space, an
              // unpunctuated dangling value still needs the full stop too.
              if (!prefix.endsWith('.') && !prefix.endsWith(':')) {
                buf.write('.');
              }
              buf.write(' ');
            }
          }
        }
        final label = (m.group(1) ?? '').trim();
        var value = _trimTrailingPunctuation((m.group(2) ?? '').trim());
        if (label.isEmpty || value.isEmpty) {
          last = m.end;
          continue;
        }

        // If a compact option value is followed by narrative tail ("It is...",
        // "This ..."), convert just the compact option and keep tail as-is.
        // Case-sensitive: a genuine new sentence starts with capitalised
        // "This"; a lowercase "this" is just an everyday word inside an
        // already-complete clause and must not be split on.
        final tailMatch = RegExp(r'\b(It is|This)\b').firstMatch(value);
        if (tailMatch != null && tailMatch.start > 0) {
          final firstPart = value.substring(0, tailMatch.start).trim();
          final firstWords =
              firstPart.split(RegExp(r'\s+')).where((w) => w.isNotEmpty).length;
          if (firstWords <= 5) {
            final tail = value.substring(tailMatch.start).trim();
            buf.write(_labelValueSentence(label, firstPart));
            if (tail.isNotEmpty) {
              if (!tail.startsWith('.') && !tail.startsWith(','))
                buf.write(' ');
              buf.write(tail);
            }
            if (!tail.endsWith('.')) buf.write('.');
            buf.write(' ');
            last = m.end;
            continue;
          }
        }

        final wordCount =
            value.split(RegExp(r'\s+')).where((w) => w.isNotEmpty).length;
        if (wordCount > 12 && value.contains(' ')) {
          buf.write('${label.trim()}: $value. ');
        } else {
          buf.write(_labelValueSentence(label, value));
          buf.write(' ');
        }
        last = m.end;
      }
      if (last < p.length) {
        final suffix = p.substring(last).trim();
        if (suffix.isNotEmpty) {
          buf.write(suffix);
          if (!suffix.endsWith('.')) buf.write('.');
        }
      }
      final rebuilt = buf
          .toString()
          .replaceAll(RegExp(r'\s{2,}'), ' ')
          .replaceAll(RegExp(r'\.\s*\.'), '.')
          .trim();
      if (rebuilt.isNotEmpty && rebuilt != p) return rebuilt;
    }

    final pairRegex = RegExp(
        r'([A-Za-z][A-Za-z /()\\-]+):\\s*([^:]+?)(?=(?:\\s+[A-Za-z][A-Za-z /()\\-]+:)|$)');
    final matches = pairRegex.allMatches(p).toList();
    if (matches.isEmpty) return null;

    final covered = matches.map((m) => m.group(0) ?? '').join(' ').trim();
    final normalizedP = p.replaceAll(RegExp(r'\s+'), ' ').trim();
    final normalizedCovered = covered.replaceAll(RegExp(r'\s+'), ' ').trim();
    if (normalizedP != normalizedCovered) return null;

    final sentences = <String>[];
    for (final m in matches) {
      final label = (m.group(1) ?? '').trim();
      final value = _trimTrailingPunctuation((m.group(2) ?? '').trim());
      if (label.isEmpty || value.isEmpty) continue;

      // Skip long prose captured as value; keep existing narrative in that case.
      final wordCount =
          value.split(RegExp(r'\s+')).where((w) => w.isNotEmpty).length;
      if (wordCount > 12 && value.contains(' ')) return null;

      sentences.add(_labelValueSentence(label, value));
    }
    if (sentences.isEmpty) return null;
    return sentences.join(' ');
  }

  String _labelValueSentence(String label, String value) {
    final l = label.trim().toLowerCase();
    // A value that already reads as a clause ("Where visible, the covering
    // appears in reasonable condition") rather than a short raw dropdown
    // value ("reasonable") should stay attached to its label with a colon,
    // not be forced through "Label is <value>." - that reading was built
    // for the old raw-dump bank and mangles the L2 rewrite's full-sentence
    // wording (e.g. "Condition is where visible, the covering appears...").
    if (RegExp(
      r'^(where|when|while|if|unless|as|since|because|although|the|this|these|those|no|all|some)\b',
      caseSensitive: false,
    ).hasMatch(value.trim())) {
      return '${label.trim()}: $value.';
    }
    if (l == 'roof type') return 'Roof type is ${value.toLowerCase()}.';
    if (l == 'condition rating')
      return 'Condition rating is ${value.toLowerCase()}.';
    if (l == 'repair type') return 'Repair type is ${value.toLowerCase()}.';
    if (l == 'made up of') return 'It is made up of ${value.toLowerCase()}.';
    if (l == 'finishes') return 'Finishes are ${value.toLowerCase()}.';
    if (l == 'security offered')
      return 'Security offered is ${value.toLowerCase()}.';
    if (l == 'door sealing condition') {
      return 'Door sealing condition is ${value.toLowerCase()}.';
    }
    if (l == 'projection type')
      return 'Projection type is ${value.toLowerCase()}.';
    if (l == 'sealing around windows') {
      return 'Sealing around windows is ${value.toLowerCase()}.';
    }
    if (l == 'status') return 'Status is ${value.toLowerCase()}.';
    if (l == 'condition') return 'Condition is ${value.toLowerCase()}.';
    if (l == 'type') return 'Type is ${value.toLowerCase()}.';
    return '${label.trim()} is ${value.toLowerCase()}.';
  }

  String _rewriteIssueRiskToken(String token) {
    final t = token.trim();
    if (t.isEmpty) return t;

    final movement = RegExp(r'^Movement status:\s*(.+)$', caseSensitive: false)
        .firstMatch(t);
    if (movement != null) {
      final v = (movement.group(1) ?? '').trim().toLowerCase();
      if (v == 'noted') return 'movement concerns were noted';
      if (v == 'recurrent') return 'recurrent movement concerns were noted';
      if (v.isNotEmpty) return 'movement status is recorded as $v';
    }

    final subsidence =
        RegExp(r'^Subsidence status:\s*(.+)$', caseSensitive: false)
            .firstMatch(t);
    if (subsidence != null) {
      final v = (subsidence.group(1) ?? '').trim().toLowerCase();
      if (v == 'investigate')
        return 'subsidence requires further investigation';
      if (v.isNotEmpty) return 'subsidence status is recorded as $v';
    }

    final dampness = RegExp(r'^Dampness status:\s*(.+)$', caseSensitive: false)
        .firstMatch(t);
    if (dampness != null) {
      final v = (dampness.group(1) ?? '').trim().toLowerCase();
      if (v == 'implement action') return 'dampness requires corrective action';
      if (v.isNotEmpty) return 'dampness status is recorded as $v';
    }

    final timber =
        RegExp(r'^Timber defect status:\s*(.+)$', caseSensitive: false)
            .firstMatch(t);
    if (timber != null) {
      final v = (timber.group(1) ?? '').trim().toLowerCase();
      if (v == 'noted') return 'timber defects were noted';
      if (v.isNotEmpty) return 'timber defect status is recorded as $v';
    }

    return t;
  }

  String _trimTrailingPunctuation(String input) =>
      input.trim().replaceFirst(RegExp(r'[.,;:!?]+\s*$'), '');

  bool _looksNarrativeChunk(String text) {
    final t = text.trim();
    if (t.isEmpty) return false;
    if (t.contains('.')) return true;
    final wc = t.split(RegExp(r'\s+')).where((w) => w.isNotEmpty).length;
    if (wc > 12) return true;
    final verbLike = RegExp(
      r'\b(is|are|was|were|has|have|should|recommended|recommend|appears|noted|includes|located)\b',
      caseSensitive: false,
    );
    return verbLike.hasMatch(t);
  }

  List<String> _dedupePhraseItems(List<String> items) {
    final seen = <String>{};
    final out = <String>[];
    for (final raw in items) {
      final item = raw.trim();
      if (item.isEmpty) continue;
      final key = item.toLowerCase().replaceAll(RegExp(r'\s+'), ' ');
      if (seen.add(key)) out.add(item);
    }
    return out;
  }

  String _naturalListSentence(String subject, List<String> items) {
    final normalizedSubject = subject.trim();
    final s = normalizedSubject.toLowerCase();
    if (items.isEmpty) return normalizedSubject;
    final first = items.first;
    if (_looksNarrativeChunk(first)) {
      return '${_trimTrailingPunctuation(items.join(' '))}.';
    }
    if (s.contains('repair')) {
      return 'Repairs noted for $normalizedSubject include ${items.join(', ')}.';
    }
    if (s.contains('location')) {
      return 'Locations recorded for $normalizedSubject include ${items.join(', ')}.';
    }
    if (s.contains('window') || s.contains('door')) {
      return 'Observed details for $normalizedSubject include ${items.join(', ')}.';
    }
    return '$normalizedSubject includes ${items.join(', ')}.';
  }

  List<String> _narrativeFromFields(
    String sectionKey,
    String screenTitle,
    List<ReportField> fields,
  ) {
    final points = <String>[];
    var checkboxYesCount = 0;
    var scalarCount = 0;
    for (final f in fields) {
      if (f.displayValue.isEmpty || f.displayValue == '-') continue;
      if (f.type == ReportFieldType.checkbox) {
        if (f.displayValue == 'Yes') {
          checkboxYesCount++;
          points.add(f.label.trim().replaceFirst(RegExp(r'[.,;:!?]+\s*$'), ''));
        }
      } else {
        scalarCount++;
        final label = f.label.trim().replaceFirst(RegExp(r'[.,;:!?]+\s*$'), '');
        final value =
            f.displayValue.trim().replaceFirst(RegExp(r'[.,;:!?]+\s*$'), '');
        points.add('$label: $value');
      }
    }
    if (points.isEmpty) return const [];
    final key = sectionKey.trim().toUpperCase();
    if (key == 'I' || key == 'J') {
      final rewritten = points.map(_rewriteIssueRiskToken).toList();
      final body = _trimTrailingPunctuation(rewritten.join(', '));
      return ['The following matters were identified in $screenTitle: $body.'];
    }
    final isOutsideLike = key == 'E' || key == 'F' || key == 'G' || key == 'H';
    if (isOutsideLike && checkboxYesCount >= 2) {
      final deduped = _dedupePhraseItems(points);
      if (scalarCount == 0) return [_naturalListSentence(screenTitle, deduped)];
      return [_naturalListSentence(screenTitle, deduped)];
    }
    return const [];
  }

  bool _titleMatchesFirstPhrase(String title, List<String> phrases) {
    if (phrases.isEmpty) return false;
    String norm(String s) => s
        .toLowerCase()
        .replaceAll(RegExp(r'\s+'), ' ')
        .replaceAll(RegExp(r'[^\w\s]'), '')
        .trim();
    final t = norm(title);
    var p = phrases.first.trim();
    if (p.startsWith(_mergedSubheadingPrefix)) {
      p = p.substring(_mergedSubheadingPrefix.length).trim();
    }
    final pn = norm(p);
    return t.isNotEmpty && t == pn;
  }

  /// Generate a PDF and return both the file path and raw bytes.
  ///
  /// The heavy work (widget layout + PDF serialization) runs entirely on
  /// a background isolate via [compute], keeping the UI thread responsive.
  ///
  /// Returning the bytes allows the caller to compute checksums without
  /// re-reading the file from disk (M6 fix).
  Future<GeneratedFileResult> generatePdf(ReportDocument doc) async {
    _reportProgress('Loading fonts', 0.05);
    final fontData = await PdfSharedUtils.loadStandardFontData();

    _reportProgress('Pre-loading images', 0.10);
    final imageCache = await _preloadAndCompressImages(doc);

    _reportProgress('Rendering pages', 0.30);

    // ── C2 FIX: Build + save PDF entirely off the main thread ────────
    final payload = _PdfBuildPayload(
      document: doc,
      config: _config,
      imageCache: imageCache,
      fontData: fontData,
    );

    final pdfBytes = await compute(_buildPdfIsolate, payload);

    _reportProgress('Saving file', 0.85);
    final path = await PdfSharedUtils.savePdfBytesToFile(pdfBytes, doc.title);

    _reportProgress('Complete', 1.0);
    AppLogger.d('PdfGen',
        'PDF saved: $path (${doc.totalScreens} screens, ${doc.totalFields} fields)');
    return GeneratedFileResult(path: path, bytes: pdfBytes);
  }

  /// Build and serialize the PDF document.  Called from the background
  /// isolate via [_buildPdfIsolate] — must not touch dart:ui or Flutter
  /// bindings.
  Future<Uint8List> _buildPdfBytes(ReportDocument doc) async {
    final pdf = pw.Document(
      title: doc.title,
      author: _config.companyName,
      creator: 'SurveyScriber',
      subject:
          '${doc.reportType.name} Report - ${doc.surveyMeta.jobRef ?? doc.surveyMeta.surveyId}',
      theme: pw.ThemeData.withFont(
        base: _fonts.base,
        bold: _fonts.bold,
        italic: _fonts.italic,
        fontFallback: _fonts.fallback,
      ),
    );

    final pages = _buildPages(doc);
    for (final page in pages) {
      pdf.addPage(page);
    }

    return await pdf.save();
  }

  // ═══════════════════════════════════════════════════════════════════
  //  C1 FIX — Image pre-loading with compression
  // ═══════════════════════════════════════════════════════════════════

  /// Pre-load and compress all signature + photo images.
  ///
  /// Photos are resized from their capture resolution (up to 2048×2048)
  /// down to 2× the PDF render dimensions.  This runs on the main thread
  /// using [dart:ui]'s hardware-accelerated platform codec, which is
  /// fast (a few ms per image).  The resized bytes are then sent to the
  /// background isolate for PDF assembly.
  ///
  /// Without this, a 2048×2048 JPEG decoded by the pdf library becomes
  /// ~16 MB of raw RGBA bitmap per image.  At 460×360 it's ~660 KB.
  /// For a 40-photo survey that's 640 MB → 26 MB — well within the
  /// Android 256 MB default heap limit.
  Future<Map<String, Uint8List>> _preloadAndCompressImages(
    ReportDocument doc,
  ) async {
    final cache = <String, Uint8List>{};

    // Collect all paths with their target resize dimensions.
    final entries = <({String path, int maxW, int maxH})>[];

    for (final sig in doc.signatures) {
      if (sig.filePath.isNotEmpty) {
        entries.add((
          path: sig.filePath,
          maxW: _sigTargetWidth,
          maxH: _sigTargetHeight,
        ));
      }
    }

    if (_config.includePhotos) {
      var photoPaths = doc.photoFilePaths;
      if (photoPaths.length > PdfSharedUtils.maxPhotosInPdf) {
        AppLogger.w(
            'PdfGen',
            'Capping photos from ${photoPaths.length} to '
                '${PdfSharedUtils.maxPhotosInPdf} to prevent OOM');
        photoPaths = photoPaths.sublist(0, PdfSharedUtils.maxPhotosInPdf);
      }
      for (final path in photoPaths) {
        entries.add((
          path: path,
          maxW: _photoTargetWidth,
          maxH: _photoTargetHeight,
        ));
      }
    }

    // Process in batches to limit concurrent memory pressure from
    // multiple simultaneous image decodes.
    for (var i = 0; i < entries.length; i += _imageBatchSize) {
      final batch = entries.skip(i).take(_imageBatchSize);
      await Future.wait(batch.map((entry) async {
        try {
          final file = File(entry.path);
          if (!await file.exists()) return;
          final rawBytes = await file.readAsBytes();
          cache[entry.path] = await _compressImageForPdf(
            rawBytes,
            maxWidth: entry.maxW,
            maxHeight: entry.maxH,
          );
        } catch (_) {
          // Skip unreadable files — _tryLoadImage shows a placeholder
        }
      }));
    }

    return cache;
  }

  /// Shrinks an image to fit within [maxWidth] x [maxHeight] keeping its
  /// shape and the camera's orientation (PNG). Returns the original bytes
  /// when they cannot be decoded.
  static Future<Uint8List> _compressImageForPdf(
    Uint8List inputBytes, {
    required int maxWidth,
    required int maxHeight,
  }) async {
    final image = await uprightImageWithin(
      inputBytes,
      maxWidth: maxWidth,
      maxHeight: maxHeight,
    );
    return image?.bytes ?? inputBytes;
  }

  // ═══════════════════════════════════════════════════════════════════
  //  PAGE BUILDING (runs inside the background isolate)
  // ═══════════════════════════════════════════════════════════════════

  List<pw.Page> _buildPages(ReportDocument doc) {
    final dateFormat = DateFormat('d MMMM yyyy');
    final accent = _config.accentColor;
    final pages = <pw.Page>[];

    // Cover page
    pages.add(_coverPage(doc, dateFormat, accent));

    // Table of contents
    if (_config.showTableOfContents && doc.reportType == ReportType.inspection) {
      pages.add(_tocPage(doc, accent));
    }

    // Content pages
    pages.add(pw.MultiPage(
      pageFormat: _config.pageFormat,
      margin: const pw.EdgeInsets.all(40),
      maxPages: PdfSharedUtils.maxTotalPages,
      header: (context) => _pageHeader(doc, accent),
      footer: _config.showPageNumbers
          ? (context) => _pageFooter(context, accent)
          : null,
      build: (context) {
        final widgets = <pw.Widget>[];

        // AI Executive Summary
        if (doc.aiExecutiveSummary != null &&
            doc.aiExecutiveSummary!.isNotEmpty) {
          widgets.addAll(_aiSummary(doc.aiExecutiveSummary!, accent));
        }

        for (var si = 0; si < doc.sections.length; si++) {
          final section = doc.sections[si];

          // Subtle separator line between sections (skip before first)
          if (si > 0 ||
              (doc.aiExecutiveSummary != null &&
                  doc.aiExecutiveSummary!.isNotEmpty)) {
            if (doc.reportType == ReportType.inspection) {
              // Every main section of the home survey starts on a new page.
              widgets.add(pw.NewPage());
            } else if (doc.reportType == ReportType.valuation) {
              // The banner never sits alone at the foot of a page.
              widgets.add(pw.SizedBox(height: 8));
              // The Valuation box (price, opinion, reinstatement) is tall and does not split: its banner needs more room.
              widgets.add(pw.NewPage(freeSpace: section.key == 'valuation_completion' ? 290 : 150));
            } else {
              widgets.add(pw.SizedBox(height: 6));
              widgets.add(pw.Divider(
                color: PdfSharedUtils.mediumGrey,
                thickness: 0.5,
                height: 1,
              ));
              widgets.add(pw.SizedBox(height: 10));
            }
          }

          // Section header bar (per-section color)
          final sectionClr = PdfSharedUtils.sectionColor(section.key, accent);
          widgets.add(pw.Container(
            width: double.infinity,
            padding: const pw.EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: pw.BoxDecoration(
              color: sectionClr,
              borderRadius: pw.BorderRadius.circular(3),
            ),
            child: pw.Text(section.title,
                style: pw.TextStyle(
                    fontWeight: pw.FontWeight.bold,
                    fontSize: 14,
                    color: PdfColors.white)),
          ));
          widgets.add(pw.SizedBox(height: 8));

          final subLabels = PdfSharedUtils.printsSubLabels(
            doc.reportType == ReportType.inspection,
            section.key,
          );
          final dashLabels = PdfSharedUtils.printsDashLabels(section.key);
          final sideBar = PdfSharedUtils.printsSideBar(
            doc.reportType == ReportType.inspection,
            section.key,
          )
              ? sectionClr
              : null;

          // AI section payload (AST preferred, legacy narrative fallback)
          final astSection = doc.aiAstPayload?.sectionFor(section.key);
          if (astSection != null && astSection.hasAnyContent) {
            widgets.addAll(_aiAstSection(astSection, accent));
            widgets.add(pw.SizedBox(height: 8));
          } else {
            final aiNarrative = doc.aiSectionNarratives[section.key];
            if (aiNarrative != null && aiNarrative.isNotEmpty) {
              widgets.addAll(_aiNarrative(aiNarrative, accent));
              widgets.add(pw.SizedBox(height: 8));
            }
          }

          var accommodationWritten = false;
          if (doc.reportType == ReportType.valuation &&
              section.key.trim().toUpperCase() == 'D' &&
              doc.accommodationSchedule.isNotEmpty) {
            widgets.addAll(
                _accommodationSchedule(doc.accommodationSchedule, accent));
            accommodationWritten = true;
          }
          for (final screen in section.screens) {
            // The valuation room-count node keeps the Property Assessment
            // section present in the document model; the structured schedule
            // above is its sole client-facing representation.
            // The per-floor Inspection screens (client, 29 Nov 2026) are the rows of the table too.
            if (doc.reportType == ReportType.valuation &&
                (screen.screenId == 'no_of_rooms' ||
                    screen.screenId.startsWith('activity_no_of_rooms'))) {
              continue;
            }
            if (section.key.trim().toUpperCase() == 'D' &&
                !accommodationWritten &&
                screen.screenId == 'group_construction_2' &&
                doc.accommodationSchedule.isNotEmpty) {
              widgets.addAll(_accommodationSchedule(
                  doc.accommodationSchedule, accent,
                  includeL2Intro: true));
              accommodationWritten = true;
            }
            final hideScreenTitle = screen.title.trim().toLowerCase() ==
                    section.title.trim().toLowerCase() ||
                _titleMatchesFirstPhrase(screen.title, screen.phrases);
            final isAboutPropertyTopMerged =
                section.key.trim().toUpperCase() == 'D' &&
                    (screen.screenId == 'group_construction_2' ||
                        screen.screenId == 'section_d_energy_merged' ||
                        screen.screenId == 'group_ground_3');
            if (screen.isMergedGroup && !isAboutPropertyTopMerged) {
              // ── Merged group (e.g. "E1 Chimney") — accent sub-header
              //    with flowing paragraphs ─────────────────────────────
              // The heading, the rating and the first lines of text share a page.
              if (subLabels &&
                  screen.phrases.isNotEmpty &&
                  PdfSharedUtils.conditionRatingLine
                      .hasMatch(screen.phrases.first.trim())) {
                widgets.add(pw.NewPage(freeSpace: 110));
              }
              if (sideBar != null) widgets.add(pw.SizedBox(height: 6));
              final mergedTitle = pw.Text(screen.title,
                  style: pw.TextStyle(
                      fontWeight: pw.FontWeight.bold,
                      fontSize: 12,
                      color: PdfSharedUtils.headerDark));
              widgets.add(sideBar != null
                  ? _sideBar(sideBar, mergedTitle)
                  : doc.reportType == ReportType.inspection
                  ? pw.Padding(
                      padding:
                          const pw.EdgeInsets.only(left: 4, top: 6, bottom: 2),
                      child: mergedTitle,
                    )
                  : pw.Container(
                      width: double.infinity,
                      padding: const pw.EdgeInsets.symmetric(
                          horizontal: 8, vertical: 4),
                      decoration: pw.BoxDecoration(
                        color: PdfColor.fromHex('#F5F5F5'),
                        border: pw.Border(
                            left: pw.BorderSide(color: sectionClr, width: 3)),
                      ),
                      child: pw.Text(screen.title,
                          style: pw.TextStyle(
                              fontWeight: pw.FontWeight.bold, fontSize: 12)),
                    ));
              // The bar runs unbroken from the heading into the rating below it.
              if (!(sideBar != null &&
                  _opensWithRating(screen.phrases) &&
                  _config.includePhrases)) {
                widgets.add(pw.SizedBox(height: 4));
              }

              if (screen.phrases.isNotEmpty && _config.includePhrases) {
                widgets.addAll(_phraseParagraphWidgets(
                  screen.phrases,
                  sectionKey: section.key,
                  screenTitle: screen.title,
                  // A repeated paragraph here belongs to another wall or window.
                  dedupe: !clientParagraphGroups.contains(screen.screenId),
                  subLabels: subLabels,
                  dashLabels: dashLabels,
                  ratingBar: sideBar,
                ));
              }
            } else if (doc.reportType == ReportType.valuation) {
              widgets.add(_valuationElement(screen));
            } else {
              // ── Individual screen — lighter heading ─────────────────
              final barBeforeRating = sideBar != null &&
                  !hideScreenTitle &&
                  _opensWithRating(screen.phrases) &&
                  _config.includePhrases;
              if (!hideScreenTitle) {
                final screenHeading = pw.Text(screen.title,
                    style: pw.TextStyle(
                        fontWeight: pw.FontWeight.bold,
                        fontSize: 11,
                        color: PdfSharedUtils.headerDark));
                if (sideBar != null) {
                  widgets.add(pw.SizedBox(height: 4));
                  widgets.add(_sideBar(sideBar, screenHeading));
                } else {
                  widgets.add(pw.Padding(
                    padding:
                        const pw.EdgeInsets.only(left: 4, top: 4, bottom: 2),
                    child: screenHeading,
                  ));
                }
              }

              // Suppress field table when phrases exist — phrases already
              // express the data in professional surveyor language.
              if (screen.phrases.isNotEmpty && _config.includePhrases) {
                if (!barBeforeRating) widgets.add(pw.SizedBox(height: 2));
                widgets.addAll(_phraseParagraphWidgets(
                  screen.phrases,
                  sectionKey: section.key,
                  screenTitle: screen.title,
                  subLabels: subLabels,
                  dashLabels: dashLabels,
                  ratingBar: sideBar,
                ));
              } else if (screen.fields.isNotEmpty) {
                final fallback = _narrativeFromFields(
                    section.key, screen.title, screen.fields);
                if (fallback.isNotEmpty) {
                  widgets.addAll(_phraseParagraphWidgets(
                    fallback,
                    sectionKey: section.key,
                    screenTitle: screen.title,
                    subLabels: subLabels,
                    dashLabels: dashLabels,
                    ratingBar: sideBar,
                  ));
                } else {
                  widgets.add(_fieldsTable(screen.fields));
                }
              }
            }

            // Surveyor's custom note
            if (screen.userNote.isNotEmpty) {
              widgets.add(pw.SizedBox(height: 4));
              widgets.add(pw.Container(
                width: double.infinity,
                padding: const pw.EdgeInsets.all(8),
                decoration: pw.BoxDecoration(
                  color: PdfColor.fromHex('#E3F2FD'),
                ),
                child: pw.RichText(
                  text: pw.TextSpan(
                    children: [
                      pw.TextSpan(
                        text: "Surveyor's Note: ",
                        style: pw.TextStyle(
                          fontSize: 10,
                          fontWeight: pw.FontWeight.bold,
                        ),
                      ),
                      pw.TextSpan(
                        text: sanitize(screen.userNote),
                        style: pw.TextStyle(
                          fontSize: 10,
                          fontStyle: pw.FontStyle.italic,
                        ),
                      ),
                    ],
                  ),
                ),
              ));
            }
            widgets.add(pw.SizedBox(height: 6));
          }
          if (section.key.trim().toUpperCase() == 'D' &&
              !accommodationWritten &&
              doc.accommodationSchedule.isNotEmpty) {
            widgets.addAll(_accommodationSchedule(
                doc.accommodationSchedule, accent,
                includeL2Intro: true));
          }
        }

        // FBS Valuation Matrix: typed by the surveyor, blank until then.
        if (doc.reportType == ReportType.valuation && doc.valuationMatrix.isNotEmpty) {
          widgets.addAll(_valuationMatrix(doc.valuationMatrix));
        }

        // AI Disclaimer
        if (doc.hasAiContent && doc.aiDisclaimer != null) {
          widgets.add(pw.SizedBox(height: 12));
          widgets.add(pw.Container(
            width: double.infinity,
            padding: const pw.EdgeInsets.all(10),
            decoration: pw.BoxDecoration(
              color: PdfColor.fromHex('#FFF3E0'),
              borderRadius: pw.BorderRadius.circular(4),
              border: pw.Border.all(color: PdfColor.fromHex('#FFE0B2')),
            ),
            child: pw.Row(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Text('\u26A0 ', style: const pw.TextStyle(fontSize: 10)),
                pw.Expanded(
                  child: pw.Text(
                    sanitize(doc.aiDisclaimer!),
                    style: const pw.TextStyle(
                      fontSize: 8,
                      color: PdfSharedUtils.grey,
                    ),
                  ),
                ),
              ],
            ),
          ));
        }

        // Professional Observations & Recommendations
        if (_config.includeRecommendations && doc.hasRecommendations) {
          widgets.addAll(_recommendationsSection(doc.recommendationItems));
        }

        // Signatures
        if (_config.includeSignatures && doc.signatures.isNotEmpty) {
          widgets.add(doc.reportType == ReportType.inspection
              ? pw.NewPage()
              : pw.SizedBox(height: 16));
          widgets.add(pw.Container(
            width: double.infinity,
            padding: const pw.EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: pw.BoxDecoration(
              color: doc.reportType == ReportType.valuation
                  ? PdfSharedUtils.valuationSectionColors['valuation_completion']
                  : accent,
              borderRadius: pw.BorderRadius.circular(4),
            ),
            child: pw.Text('Signatures',
                style: pw.TextStyle(
                    fontWeight: pw.FontWeight.bold,
                    fontSize: 13,
                    color: PdfColors.white)),
          ));
          widgets.add(pw.SizedBox(height: 10));
          for (final sig in doc.signatures) {
            widgets.add(_signatureCard(sig, accent));
          }
        }

        return widgets;
      },
    ));

    // Photo pages
    if (_config.includePhotos && doc.photoFilePaths.isNotEmpty) {
      final cappedPaths =
          doc.photoFilePaths.length > PdfSharedUtils.maxPhotosInPdf
              ? doc.photoFilePaths.sublist(0, PdfSharedUtils.maxPhotosInPdf)
              : doc.photoFilePaths;
      pages.addAll(_buildPhotoPages(cappedPaths));
    }

    return pages;
  }

  pw.Page _coverPage(
    ReportDocument doc,
    DateFormat dateFormat,
    PdfColor accent,
  ) {
    final meta = doc.surveyMeta;
    final isInspection = doc.reportType == ReportType.inspection;
    final mainTitle = isInspection ? 'Home Buyer Report' : 'Property Valuation Report';
    final subtitle =
        isInspection ? meta.reportLevel : 'Mortgage Valuation Report';
    final company = _config.reportCompanyName.trim();
    final logo = _config.reportCompanyLogo;

    final bannerText = pw.Column(
      mainAxisSize: pw.MainAxisSize.min,
      children: [
        if (company.isNotEmpty) ...[
          pw.Text(company,
              textAlign: pw.TextAlign.center,
              style: pw.TextStyle(
                  fontSize: 20,
                  fontWeight: pw.FontWeight.bold,
                  color: PdfColors.white)),
          pw.SizedBox(height: 4),
        ],
        pw.Text(mainTitle,
            style: pw.TextStyle(
                fontSize: company.isEmpty ? 28 : 16,
                fontWeight: pw.FontWeight.bold,
                color: PdfColors.white)),
        if (isInspection) ...[
          pw.SizedBox(height: 4),
          pw.Text(subtitle,
              style: const pw.TextStyle(fontSize: 14, color: PdfColors.white)),
        ],
      ],
    );

    // Build the property details table rows.
    final tableRows = <_CoverTableEntry>[
      _CoverTableEntry('Property Address', meta.address ?? meta.title),
      if (meta.clientName != null)
        _CoverTableEntry('Client Name', meta.clientName!),
      if (meta.jobRef != null) _CoverTableEntry('Job Reference', meta.jobRef!),
      if (meta.inspectionDate != null)
        _CoverTableEntry(
            'Inspection Date', dateFormat.format(meta.inspectionDate!)),
      _CoverTableEntry('Report Generated',
          DateFormat('d MMMM yyyy, h:mm a').format(doc.generatedAt)),
      if (meta.surveyDuration != null)
        _CoverTableEntry(
            'Survey Duration', _formatDuration(meta.surveyDuration!)),
    ];

    return pw.Page(
      pageFormat: _config.pageFormat,
      margin: const pw.EdgeInsets.all(40),
      build: (context) {
        return pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.center,
          children: [
            // ── Full-width accent banner ───────────────────────────
            pw.Container(
              width: double.infinity,
              constraints: const pw.BoxConstraints(minHeight: 80),
              padding: const pw.EdgeInsets.all(10),
              decoration: pw.BoxDecoration(
                color: accent,
                borderRadius: pw.BorderRadius.circular(4),
              ),
              alignment: pw.Alignment.center,
              child: logo == null
                  ? bannerText
                  : pw.Row(
                      children: [
                        // The empty end keeps the text in the middle of the bar.
                        pw.SizedBox(
                          width: 80,
                          height: 64,
                          child: pw.Image(pw.MemoryImage(logo),
                              fit: pw.BoxFit.contain,
                              alignment: pw.Alignment.centerLeft),
                        ),
                        pw.SizedBox(width: 8),
                        pw.Expanded(child: bannerText),
                        pw.SizedBox(width: 88),
                      ],
                    ),
            ),

            pw.SizedBox(height: 30),

            // ── Property name (the valuation cover goes straight to the table) ──
            if (isInspection) ...[
              pw.Text(meta.title,
                  textAlign: pw.TextAlign.center,
                  style: pw.TextStyle(
                      fontSize: 18,
                      fontWeight: pw.FontWeight.bold,
                      color: PdfSharedUtils.headerDark)),
              if (meta.address != null && meta.address != meta.title) ...[
                pw.SizedBox(height: 6),
                pw.Text(meta.address!,
                    textAlign: pw.TextAlign.center,
                    style: const pw.TextStyle(
                        fontSize: 12, color: PdfSharedUtils.grey)),
              ],
            ],

            pw.SizedBox(height: 30),

            // ── Property details table ─────────────────────────────
            pw.Table(
              border: pw.TableBorder.all(
                  color: PdfSharedUtils.lightGrey, width: 0.5),
              columnWidths: {
                0: const pw.FlexColumnWidth(2),
                1: const pw.FlexColumnWidth(3),
              },
              children: [
                for (var i = 0; i < tableRows.length; i++)
                  pw.TableRow(
                    decoration: pw.BoxDecoration(
                      color:
                          i.isEven ? PdfSharedUtils.lightGrey : PdfColors.white,
                    ),
                    children: [
                      pw.Padding(
                        padding: const pw.EdgeInsets.symmetric(
                            horizontal: 10, vertical: 7),
                        child: pw.Text(tableRows[i].label,
                            style: pw.TextStyle(
                                fontSize: 10,
                                fontWeight: pw.FontWeight.bold,
                                color: PdfSharedUtils.grey)),
                      ),
                      pw.Padding(
                        padding: const pw.EdgeInsets.symmetric(
                            horizontal: 10, vertical: 7),
                        child: pw.Text(tableRows[i].value,
                            style: const pw.TextStyle(
                                fontSize: 10, color: PdfSharedUtils.textDark)),
                      ),
                    ],
                  ),
              ],
            ),

            pw.Spacer(),

            // ── Bottom disclaimer (home survey cover only) ─────────
            if (isInspection) ...[
              pw.Text(
                'This report is for the sole use of the named client and should '
                'not be relied upon by any third party.',
                textAlign: pw.TextAlign.center,
                style: pw.TextStyle(
                    fontSize: 8,
                    fontStyle: pw.FontStyle.italic,
                    color: PdfSharedUtils.grey),
              ),
              pw.SizedBox(height: 10),
              pw.Text('SurveyScriber Professional Report',
                  textAlign: pw.TextAlign.center,
                  style: pw.TextStyle(
                      fontSize: 9,
                      fontWeight: pw.FontWeight.bold,
                      color: accent)),
            ],
          ],
        );
      },
    );
  }

  String _formatDuration(Duration d) => PdfSharedUtils.formatDuration(d);

  pw.Page _tocPage(ReportDocument doc, PdfColor accent) {
    return pw.MultiPage(
      pageFormat: _config.pageFormat,
      margin: const pw.EdgeInsets.all(40),
      maxPages: 3,
      build: (context) {
        return [
          pw.Text('Table of Contents',
              style: pw.TextStyle(
                  fontSize: 20, fontWeight: pw.FontWeight.bold, color: accent)),
          pw.SizedBox(height: 16),
          pw.Divider(color: accent, thickness: 1),
          pw.SizedBox(height: 12),
          for (var i = 0; i < doc.sections.length; i++)
            pw.Padding(
              padding: const pw.EdgeInsets.only(bottom: 6),
              child: pw.Row(children: [
                pw.Container(
                  width: 24,
                  height: 24,
                  decoration: pw.BoxDecoration(
                    color: PdfSharedUtils.sectionColor(
                        doc.sections[i].key, accent),
                    borderRadius: pw.BorderRadius.circular(12),
                  ),
                  child: pw.Center(
                    child: pw.Text('${i + 1}',
                        style: pw.TextStyle(
                            fontSize: 10,
                            fontWeight: pw.FontWeight.bold,
                            color: PdfColors.white)),
                  ),
                ),
                pw.SizedBox(width: 10),
                pw.Expanded(
                  child: pw.Text(doc.sections[i].title,
                      style: const pw.TextStyle(fontSize: 11)),
                ),
                pw.Text('${doc.sections[i].screens.length} items',
                    style: const pw.TextStyle(
                        fontSize: 9, color: PdfSharedUtils.grey)),
              ]),
            ),
        ];
      },
    );
  }

  pw.Widget _pageHeader(ReportDocument doc, PdfColor accent) {
    final reportLabel = doc.reportType == ReportType.inspection
        ? '${doc.surveyMeta.reportLevel} Report'
        : 'Property Valuation Report';
    return pw.Container(
      margin: const pw.EdgeInsets.only(bottom: 8),
      padding: const pw.EdgeInsets.only(bottom: 4),
      decoration: pw.BoxDecoration(
        border: pw.Border(bottom: pw.BorderSide(color: accent, width: 0.5)),
      ),
      child: pw.Row(
        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
        children: [
          pw.Text(reportLabel,
              style: pw.TextStyle(
                  fontSize: 8, fontWeight: pw.FontWeight.bold, color: accent)),
          pw.Expanded(
            child: pw.Text(
                doc.reportType == ReportType.valuation &&
                        (doc.surveyMeta.jobRef ?? '').trim().isNotEmpty
                    ? 'Valuation - ${doc.surveyMeta.jobRef!.trim()}'
                    : doc.surveyMeta.title,
                textAlign: pw.TextAlign.center,
                style: const pw.TextStyle(
                    fontSize: 8, color: PdfSharedUtils.headerDark)),
          ),
          pw.Text(_config.companyName,
              style: const pw.TextStyle(
                  fontSize: 8, color: PdfSharedUtils.headerDark)),
        ],
      ),
    );
  }

  pw.Widget _pageFooter(pw.Context context, PdfColor accent) {
    return pw.Container(
      margin: const pw.EdgeInsets.only(top: 8),
      padding: const pw.EdgeInsets.only(top: 4),
      decoration: pw.BoxDecoration(
        border: pw.Border(top: pw.BorderSide(color: accent, width: 0.5)),
      ),
      child: pw.Row(
        children: [
          pw.Expanded(
            child: pw.Text('Generated by SurveyScriber',
                style: const pw.TextStyle(
                    fontSize: 7, color: PdfSharedUtils.headerDark)),
          ),
          pw.Expanded(
            child: pw.Text(_config.reportCompanyName.trim(),
                textAlign: pw.TextAlign.center,
                style: const pw.TextStyle(
                    fontSize: 7, color: PdfSharedUtils.headerDark)),
          ),
          pw.Expanded(
            child: pw.Text('Page ${context.pageNumber} of ${context.pagesCount}',
                textAlign: pw.TextAlign.right,
                style: const pw.TextStyle(
                    fontSize: 7, color: PdfSharedUtils.headerDark)),
          ),
        ],
      ),
    );
  }

  /// One element of the valuation report (client sample, 13 Nov 2026): the element name in a shaded
  /// left cell, its sentences on the right.
  /// The sample report prints the lead words of the two Limitations notes in bold.
  pw.Widget _valuationParagraph(String screenId, String text) {
    final clean = sanitize(text);
    final lead = screenId == 'val_limitations'
        ? const ['No inspection restrictions:', 'Restricted access:'].where(clean.startsWith).firstOrNull
        : null;
    if (lead == null) {
      return pw.Text(clean, textAlign: pw.TextAlign.justify, style: const pw.TextStyle(fontSize: 9));
    }
    return pw.RichText(
      textAlign: pw.TextAlign.justify,
      text: pw.TextSpan(
        style: const pw.TextStyle(fontSize: 9),
        children: [
          pw.TextSpan(text: lead, style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 9)),
          pw.TextSpan(text: clean.substring(lead.length)),
        ],
      ),
    );
  }

  pw.Widget _valuationElement(ReportScreen screen) {
    final paragraphs = <String>[];
    if (_config.includePhrases && screen.phrases.isNotEmpty) {
      paragraphs.addAll(screen.phrases);
    } else {
      for (final f in screen.fields) {
        if (f.displayValue.isNotEmpty) paragraphs.add('${f.label}: ${f.displayValue}');
      }
    }
    if (paragraphs.isEmpty) return pw.SizedBox();
    final border = pw.BorderSide(color: PdfColor.fromHex('#595959'), width: 0.8);
    return pw.Padding(
      padding: const pw.EdgeInsets.only(bottom: 3),
      child: pw.Table(
        border: pw.TableBorder(
          top: border,
          bottom: border,
          left: border,
          right: border,
          verticalInside: border,
        ),
        defaultVerticalAlignment: pw.TableCellVerticalAlignment.full,
        columnWidths: {
          0: const pw.FlexColumnWidth(1),
          1: const pw.FlexColumnWidth(3),
        },
        children: [
          pw.TableRow(
            children: [
              pw.Container(
                color: PdfColor.fromHex('#EAF1F4'),
                alignment: pw.Alignment.centerLeft,
                padding: const pw.EdgeInsets.all(7),
                child: pw.Text(sanitize(screen.title),
                    style: pw.TextStyle(
                        fontWeight: pw.FontWeight.bold,
                        fontSize: 9,
                        color: PdfColor.fromHex('#24566A'))),
              ),
              pw.Padding(
                padding: const pw.EdgeInsets.all(7),
                child: pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    for (final text in paragraphs)
                      pw.Padding(
                        padding: const pw.EdgeInsets.only(bottom: 4),
                        child: _valuationParagraph(screen.screenId, text),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  pw.Widget _fieldsTable(List<ReportField> fields) {
    return pw.Table(
      border: pw.TableBorder.all(color: PdfSharedUtils.lightGrey, width: 0.5),
      columnWidths: {
        0: const pw.FlexColumnWidth(2),
        1: const pw.FlexColumnWidth(3),
      },
      children: [
        for (var i = 0; i < fields.length; i++)
          pw.TableRow(
            decoration: pw.BoxDecoration(
              color: i.isEven ? PdfColors.white : PdfColor.fromHex('#F9F9F9'),
            ),
            children: [
              pw.Padding(
                padding:
                    const pw.EdgeInsets.symmetric(horizontal: 8, vertical: 5),
                child: pw.Text(sanitize(fields[i].label),
                    style: pw.TextStyle(
                        fontSize: 10, fontWeight: pw.FontWeight.bold)),
              ),
              pw.Padding(
                padding:
                    const pw.EdgeInsets.symmetric(horizontal: 8, vertical: 5),
                child: pw.Text(
                  fields[i].displayValue.isEmpty
                      ? '-'
                      : sanitize(fields[i].displayValue),
                  style: pw.TextStyle(
                    fontSize: 10,
                    color: _fieldValueColor(fields[i]),
                  ),
                ),
              ),
            ],
          ),
      ],
    );
  }

  List<pw.Widget> _valuationMatrix(List<List<String>> rows) {
    const headers = ValuationMatrix.headers;
    pw.Widget cell(String value, {bool header = false, bool name = false, bool centre = false}) {
      return pw.Container(
        alignment: centre ? pw.Alignment.center : pw.Alignment.centerLeft,
        constraints: const pw.BoxConstraints(minHeight: 17),
        padding: const pw.EdgeInsets.symmetric(horizontal: 4, vertical: 3),
        child: pw.Text(
          sanitize(value),
          style: pw.TextStyle(
            fontSize: 8,
            fontWeight: header || name ? pw.FontWeight.bold : pw.FontWeight.normal,
            color: header || name ? PdfColor.fromHex('#24566A') : PdfSharedUtils.headerDark,
          ),
        ),
      );
    }

    return <pw.Widget>[
      pw.SizedBox(height: 14),
      pw.Padding(
        padding: const pw.EdgeInsets.only(left: 4, bottom: 4),
        child: pw.Text(
          ValuationMatrix.title,
          style: pw.TextStyle(
            fontWeight: pw.FontWeight.bold,
            fontSize: 11,
            color: PdfSharedUtils.headerDark,
          ),
        ),
      ),
      pw.Table(
        border: pw.TableBorder.all(color: PdfColor.fromHex('#7F8C93'), width: 0.5),
        columnWidths: const <int, pw.TableColumnWidth>{
          0: pw.FlexColumnWidth(1.35),
          1: pw.FlexColumnWidth(1),
          2: pw.FlexColumnWidth(1),
          3: pw.FlexColumnWidth(1),
          4: pw.FlexColumnWidth(1),
          5: pw.FlexColumnWidth(1),
          6: pw.FlexColumnWidth(1),
        },
        children: <pw.TableRow>[
          pw.TableRow(
            decoration: pw.BoxDecoration(color: PdfColor.fromHex('#EAF1F4')),
            children: [for (var i = 0; i < headers.length; i++) cell(headers[i], header: true, centre: i > 0)],
          ),
          for (final row in rows)
            pw.TableRow(
              children: [
                cell(row.isEmpty ? '' : row.first, name: true),
                for (var c = 1; c < headers.length; c++) cell(c < row.length ? row[c] : '', centre: true),
              ],
            ),
        ],
      ),
    ];
  }

  List<pw.Widget> _accommodationSchedule(
    List<AccommodationScheduleRow> rows,
    PdfColor accent, {
    bool includeL2Intro = false,
  }) {
    if (rows.isEmpty) return const <pw.Widget>[];
    const headers = <String>[
      'Floor',
      'Living',
      'Beds',
      'Bath / shower',
      'WC',
      'Kitchen',
      'Utility',
      'Conserv.',
      'Other',
    ];

    pw.Widget cell(String value, {bool header = false, bool floor = false}) {
      return pw.Container(
        alignment: pw.Alignment.center,
        padding: const pw.EdgeInsets.symmetric(horizontal: 3, vertical: 5),
        child: pw.Text(
          sanitize(value.isEmpty ? '-' : value),
          textAlign: pw.TextAlign.center,
          style: pw.TextStyle(
            fontSize: header ? 7 : 7.5,
            fontWeight:
                header || floor ? pw.FontWeight.bold : pw.FontWeight.normal,
            color: header ? PdfColors.white : PdfSharedUtils.headerDark,
          ),
        ),
      );
    }

    var floorList = '';
    if (includeL2Intro) {
      final floors = rows.map((r) => r.floor).toList();
      if (floors.length == 1) {
        floorList = floors.first;
      } else if (floors.length == 2) {
        floorList = '${floors[0]} and ${floors[1]}';
      } else {
        floorList =
            '${floors.sublist(0, floors.length - 1).join(', ')} and ${floors.last}';
      }
    }

    return <pw.Widget>[
      pw.Padding(
        padding: const pw.EdgeInsets.only(left: 4, top: 4, bottom: 4),
        child: pw.Text(
          'Accommodation',
          style: pw.TextStyle(
            fontWeight: pw.FontWeight.bold,
            fontSize: 11,
            color: PdfSharedUtils.headerDark,
          ),
        ),
      ),
      if (includeL2Intro)
        pw.Padding(
          padding: const pw.EdgeInsets.only(left: 4, bottom: 6),
          child: pw.Text(
            'The accommodation comprises: $floorList. The accommodation schedule contained within this report is provided for identification purposes only.',
            style: const pw.TextStyle(fontSize: 9),
          ),
        ),
      pw.Table(
        border: pw.TableBorder.all(
          color: PdfSharedUtils.lightGrey,
          width: 0.5,
        ),
        columnWidths: const <int, pw.TableColumnWidth>{
          0: pw.FlexColumnWidth(1.5),
          1: pw.FlexColumnWidth(0.85),
          2: pw.FlexColumnWidth(0.75),
          3: pw.FlexColumnWidth(1.0),
          4: pw.FlexColumnWidth(0.65),
          5: pw.FlexColumnWidth(0.85),
          6: pw.FlexColumnWidth(0.8),
          7: pw.FlexColumnWidth(0.95),
          8: pw.FlexColumnWidth(1.65),
        },
        children: <pw.TableRow>[
          pw.TableRow(
            decoration: pw.BoxDecoration(color: accent),
            children:
                headers.map((value) => cell(value, header: true)).toList(),
          ),
          for (var i = 0; i < rows.length; i++)
            pw.TableRow(
              decoration: pw.BoxDecoration(
                color: i.isEven ? PdfColors.white : PdfColor.fromHex('#F7F9FB'),
              ),
              children: <pw.Widget>[
                cell(rows[i].floor, floor: true),
                cell(rows[i].livingRooms),
                cell(rows[i].bedrooms),
                cell(rows[i].bathOrShowerRooms),
                cell(rows[i].separateToilets),
                cell(rows[i].kitchens),
                cell(rows[i].utilityRooms),
                cell(rows[i].conservatories),
                cell(rows[i].otherRooms),
              ],
            ),
        ],
      ),
      pw.SizedBox(height: 8),
    ];
  }

  pw.Widget _signatureCard(ReportSignature sig, PdfColor accent) {
    return pw.Container(
      margin: const pw.EdgeInsets.only(bottom: 10),
      padding: const pw.EdgeInsets.all(10),
      decoration: pw.BoxDecoration(
        border: pw.Border.all(color: PdfSharedUtils.lightGrey),
        borderRadius: pw.BorderRadius.circular(4),
      ),
      child: pw.Row(children: [
        _tryLoadImage(sig.filePath, width: 120, height: 50),
        pw.SizedBox(width: 16),
        pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            pw.Text(sig.signerName,
                style:
                    pw.TextStyle(fontSize: 10, fontWeight: pw.FontWeight.bold)),
            pw.Text(sig.signerRole,
                style: pw.TextStyle(fontSize: 9, color: accent)),
            pw.Text(DateFormat('d MMM yyyy, h:mm a').format(sig.signedAt),
                style: const pw.TextStyle(
                    fontSize: 8, color: PdfSharedUtils.grey)),
          ],
        ),
      ]),
    );
  }

  // ── AI Widgets ──────────────────────────────────────────────────────

  List<pw.Widget> _aiAstSection(ReportAstSection section, PdfColor accent) {
    final widgets = <pw.Widget>[];
    final bodyDecor = pw.BoxDecoration(
      color: PdfColor.fromHex('#F8F9FA'),
      border: pw.Border(left: pw.BorderSide(color: accent, width: 2)),
    );
    const bodyStyle = pw.TextStyle(fontSize: 8, lineSpacing: 2.5);

    widgets.add(
      pw.Container(
        width: double.infinity,
        padding: const pw.EdgeInsets.fromLTRB(10, 10, 10, 2),
        decoration: bodyDecor,
        child: pw.Text(
          _astSectionTitle(section),
          style: pw.TextStyle(
            fontSize: 8,
            fontWeight: pw.FontWeight.bold,
            color: accent,
          ),
        ),
      ),
    );

    final paragraphBlocks = <String>[];
    final normalizedRating = sanitize(section.conditionRating ?? '').trim();
    if (normalizedRating.isNotEmpty) {
      paragraphBlocks.add('Condition Rating: $normalizedRating');
    }
    paragraphBlocks.addAll(section.orderedParagraphs
        .map((value) => sanitize(value).trim())
        .where((value) => value.isNotEmpty));

    for (var i = 0; i < paragraphBlocks.length; i++) {
      widgets.add(
        pw.Container(
          width: double.infinity,
          padding: const pw.EdgeInsets.symmetric(horizontal: 10),
          decoration: bodyDecor,
          child: pw.Text(paragraphBlocks[i], style: bodyStyle),
        ),
      );
      if (i < paragraphBlocks.length - 1) {
        widgets.add(pw.SizedBox(height: _astParagraphGap));
      }
    }

    widgets.add(
      pw.Container(
        width: double.infinity,
        padding: const pw.EdgeInsets.fromLTRB(10, 2, 10, 10),
        decoration: bodyDecor,
        child: pw.SizedBox(height: 0),
      ),
    );

    return widgets;
  }

  String _astSectionTitle(ReportAstSection section) {
    final title = sanitize(section.title).trim();
    if (title.isEmpty) return 'AI Narrative';
    return title;
  }

  List<pw.Widget> _aiSummary(String summary, PdfColor accent) {
    final cleanText = sanitize(summary);
    // Split into paragraphs so each Container fits within a single page.
    // pw.Container is NOT a SpanningWidget — it can't break across pages.
    final paragraphs = cleanText
        .split(RegExp(r'\n\n+'))
        .map((p) => p.trim())
        .where((p) => p.isNotEmpty)
        .toList();

    final bodyDecor = pw.BoxDecoration(
      color: PdfColor.fromHex('#F8F9FA'),
      border: pw.Border(left: pw.BorderSide(color: accent, width: 3)),
    );
    const bodyStyle = pw.TextStyle(fontSize: 9, lineSpacing: 3.5);

    return [
      // Header bar (fixed height — safe)
      pw.Container(
        width: double.infinity,
        padding: const pw.EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: pw.BoxDecoration(
          color: accent,
          borderRadius: pw.BorderRadius.circular(4),
        ),
        child: pw.Row(children: [
          pw.Text('Executive Summary',
              style: pw.TextStyle(
                  fontWeight: pw.FontWeight.bold,
                  fontSize: 13,
                  color: PdfColors.white)),
          pw.SizedBox(width: 8),
          pw.Container(
            padding: const pw.EdgeInsets.symmetric(horizontal: 5, vertical: 1),
            decoration: pw.BoxDecoration(
              color: PdfColors.white,
              borderRadius: pw.BorderRadius.circular(3),
            ),
            child: pw.Text('AI',
                style: pw.TextStyle(
                    fontSize: 8,
                    fontWeight: pw.FontWeight.bold,
                    color: accent)),
          ),
        ]),
      ),
      pw.SizedBox(height: 8),
      // Each paragraph in its own Container so MultiPage can break between them
      for (var i = 0; i < paragraphs.length; i++)
        pw.Container(
          width: double.infinity,
          padding: pw.EdgeInsets.fromLTRB(
            12,
            i == 0 ? 12 : 4,
            12,
            i == paragraphs.length - 1 ? 12 : 4,
          ),
          decoration: bodyDecor,
          child: pw.Text(paragraphs[i], style: bodyStyle),
        ),
      pw.SizedBox(height: 16),
    ];
  }

  List<pw.Widget> _aiNarrative(String narrative, PdfColor accent) {
    final cleanText = sanitize(narrative);
    final paragraphs = cleanText
        .split(RegExp(r'\n\n+'))
        .map((p) => p.trim())
        .where((p) => p.isNotEmpty)
        .toList();

    final bodyDecor = pw.BoxDecoration(
      color: PdfColor.fromHex('#F8F9FA'),
      border: pw.Border(left: pw.BorderSide(color: accent, width: 2)),
    );
    const bodyStyle = pw.TextStyle(fontSize: 8, lineSpacing: 2.5);

    return [
      // Label row
      pw.Container(
        width: double.infinity,
        padding: const pw.EdgeInsets.fromLTRB(10, 10, 10, 2),
        decoration: bodyDecor,
        child: pw.Text('AI Narrative',
            style: pw.TextStyle(
                fontSize: 8, fontWeight: pw.FontWeight.bold, color: accent)),
      ),
      // Body paragraphs — each in its own Container for page-safe rendering
      for (var i = 0; i < paragraphs.length; i++)
        pw.Container(
          width: double.infinity,
          padding: pw.EdgeInsets.fromLTRB(
            10,
            4,
            10,
            i == paragraphs.length - 1 ? 10 : 4,
          ),
          decoration: bodyDecor,
          child: pw.Text(paragraphs[i], style: bodyStyle),
        ),
    ];
  }

  // ── Recommendations Widgets ────────────────────────────────────────

  static const _tealAccent = PdfColor(0.0, 0.41, 0.36); // #00695C

  List<pw.Widget> _recommendationsSection(
    List<ReportRecommendationItem> items,
  ) {
    final widgets = <pw.Widget>[];

    widgets.add(pw.SizedBox(height: 16));

    // Section header bar — teal
    widgets.add(pw.Container(
      width: double.infinity,
      padding: const pw.EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: pw.BoxDecoration(
        color: _tealAccent,
        borderRadius: pw.BorderRadius.circular(4),
      ),
      child: pw.Text('Professional Observations & Recommendations',
          style: pw.TextStyle(
              fontWeight: pw.FontWeight.bold,
              fontSize: 13,
              color: PdfColors.white)),
    ));
    widgets.add(pw.SizedBox(height: 10));

    // Group by category
    final grouped = <String, List<ReportRecommendationItem>>{};
    for (final item in items) {
      grouped.putIfAbsent(item.category, () => []).add(item);
    }

    for (final entry in grouped.entries) {
      // Category sub-header
      widgets.add(pw.Container(
        width: double.infinity,
        padding: const pw.EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        decoration: pw.BoxDecoration(
          color: PdfColor.fromHex('#E0F2F1'),
          border: pw.Border(
              left: const pw.BorderSide(color: _tealAccent, width: 3)),
        ),
        child: pw.Text(entry.key,
            style: pw.TextStyle(
                fontWeight: pw.FontWeight.bold,
                fontSize: 10,
                color: _tealAccent)),
      ));
      widgets.add(pw.SizedBox(height: 4));

      // Table: Severity | Screen | Observation | Recommendation
      widgets.add(pw.Table(
        border: pw.TableBorder.all(color: PdfSharedUtils.lightGrey, width: 0.5),
        columnWidths: {
          0: const pw.FixedColumnWidth(55),
          1: const pw.FlexColumnWidth(1.5),
          2: const pw.FlexColumnWidth(2),
          3: const pw.FlexColumnWidth(2.5),
        },
        children: [
          // Header row
          pw.TableRow(
            decoration: const pw.BoxDecoration(
              color: PdfColor(0.95, 0.95, 0.95),
            ),
            children: [
              _recHeaderCell('Severity'),
              _recHeaderCell('Screen'),
              _recHeaderCell('Observation'),
              _recHeaderCell('Recommendation'),
            ],
          ),
          // Data rows
          for (var i = 0; i < entry.value.length; i++)
            pw.TableRow(
              decoration: pw.BoxDecoration(
                color: i.isEven ? PdfColors.white : PdfColor.fromHex('#F9F9F9'),
              ),
              children: [
                _recSeverityCell(entry.value[i].severity),
                _recDataCell(entry.value[i].screenTitle),
                _recDataCell(entry.value[i].reason),
                _recDataCell(entry.value[i].suggestedText),
              ],
            ),
        ],
      ));
      widgets.add(pw.SizedBox(height: 8));
    }

    // Footer
    widgets.add(pw.Container(
      width: double.infinity,
      padding: const pw.EdgeInsets.all(8),
      decoration: pw.BoxDecoration(
        color: PdfColor.fromHex('#F5F5F5'),
        borderRadius: pw.BorderRadius.circular(3),
      ),
      child: pw.Text(
        'Based on RICS Home Survey Standard guidelines.',
        style: const pw.TextStyle(fontSize: 7, color: PdfSharedUtils.grey),
      ),
    ));

    return widgets;
  }

  pw.Widget _recHeaderCell(String text) {
    return pw.Padding(
      padding: const pw.EdgeInsets.symmetric(horizontal: 6, vertical: 4),
      child: pw.Text(text,
          style: pw.TextStyle(fontSize: 8, fontWeight: pw.FontWeight.bold)),
    );
  }

  pw.Widget _recDataCell(String text) {
    return pw.Padding(
      padding: const pw.EdgeInsets.symmetric(horizontal: 6, vertical: 4),
      child: pw.Text(sanitize(text), style: const pw.TextStyle(fontSize: 8)),
    );
  }

  pw.Widget _recSeverityCell(String severity) {
    final color = switch (severity) {
      'High' => PdfColor.fromHex('#C62828'),
      'Moderate' => PdfColor.fromHex('#E65100'),
      _ => PdfColor.fromHex('#1565C0'),
    };
    return pw.Padding(
      padding: const pw.EdgeInsets.symmetric(horizontal: 6, vertical: 4),
      child: pw.Text(severity,
          style: pw.TextStyle(
              fontSize: 8, fontWeight: pw.FontWeight.bold, color: color)),
    );
  }

  // ═══════════════════════════════════════════════════════════════════
  //  SHARED HELPERS
  // ═══════════════════════════════════════════════════════════════════

  PdfColor _fieldValueColor(ReportField field) {
    // Color-code condition ratings
    if (field.type == ReportFieldType.dropdown &&
        field.rawValue != null &&
        ['1', '2', '3'].contains(field.rawValue)) {
      return PdfSharedUtils.conditionColor(field.rawValue!);
    }
    return PdfSharedUtils.textDark;
  }

  pw.Widget _tryLoadImage(String filePath,
      {required double width, required double height}) {
    final bytes = _imageCache[filePath];
    if (bytes != null) {
      final image = pw.MemoryImage(bytes);
      return pw.Image(image,
          width: width, height: height, fit: pw.BoxFit.contain);
    }
    return pw.Container(
      width: width,
      height: height,
      color: PdfSharedUtils.lightGrey,
      child: pw.Center(
        child: pw.Text('Image unavailable',
            style: const pw.TextStyle(fontSize: 7)),
      ),
    );
  }

  List<pw.Page> _buildPhotoPages(List<String> photoPaths) {
    final pages = <pw.Page>[];
    const photosPerPage = 4;

    for (var i = 0; i < photoPaths.length; i += photosPerPage) {
      final batch = photoPaths.skip(i).take(photosPerPage).toList();
      pages.add(pw.Page(
        pageFormat: _config.pageFormat,
        margin: const pw.EdgeInsets.all(40),
        build: (context) {
          return pw.Column(
            children: [
              pw.Text('Photos (${i ~/ photosPerPage + 1})',
                  style: pw.TextStyle(
                      fontSize: 12, fontWeight: pw.FontWeight.bold)),
              pw.SizedBox(height: 12),
              pw.Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final path in batch)
                    _tryLoadImage(path, width: 230, height: 180),
                ],
              ),
            ],
          );
        },
      ));
    }

    return pages;
  }

  void _reportProgress(String stage, double percent) {
    onProgress?.call(ExportProgress(
      stage: stage,
      percent: percent,
      message: stage,
    ));
  }
}

/// Label–value pair for the cover page property details table.
class _CoverTableEntry {
  const _CoverTableEntry(this.label, this.value);
  final String label;
  final String value;
}
