import 'dart:convert';
import 'dart:io';

import 'package:archive/archive.dart';
import 'package:flutter/foundation.dart';
import 'package:intl/intl.dart';
import 'package:path_provider/path_provider.dart';
import 'package:pdf/pdf.dart';

import '../../../../core/utils/logger.dart';
import '../../../property_valuation/domain/valuation_matrix.dart';
import '../../domain/models/export_config.dart';
import '../../domain/models/report_document.dart';
import 'pdf_shared_utils.dart';
import 'report_image.dart';

/// Generates DOCX files from [ReportDocument] using pure Dart XML +
/// the `archive` package for ZIP compression.
///
/// DOCX is essentially a ZIP containing XML files following the Open XML spec.
class DocxGeneratorService {
  static const _logoDocPrId = 99999;
  // The logo floats at the left end of the first page's header (client, 11 Dec 2026: logo and header text more visible).
  static const _logoMaxWidthEmu = 1100000;
  static const _logoMaxHeightEmu = 860000;

  /// A table on the text margins. Word draws a table's left edge one cell margin
  /// outside the indent, so the indent equals the table's left cell margin.
  static String _fullWidthTable(int leftCellMargin) =>
      '<w:tblW w:w="9638" w:type="dxa"/>'
      '<w:tblInd w:w="$leftCellMargin" w:type="dxa"/><w:tblLayout w:type="fixed"/>';

  DocxGeneratorService(this._config);

  final ExportConfig _config;

  void Function(ExportProgress)? onProgress;

  Future<GeneratedFileResult> generateDocx(ReportDocument doc) async {
    _reportProgress('Loading images', 0.05);
    final images = await _preloadImages(doc);

    _reportProgress('Building document structure', 0.15);

    final archive = Archive();

    // [Content_Types].xml — includes image MIME types when images are present
    final isInspection = doc.reportType == ReportType.inspection;
    _addContentTypes(archive, images);

    // _rels/.rels
    _addRels(archive);

    // word/_rels/document.xml.rels — includes image relationships
    _addDocumentRels(archive, images);

    // word/media/ — embedded image files
    _addMediaFiles(archive, images);

    // word/styles.xml
    // The valuation report uses the home survey's type styles (client sample, 13 Nov 2026).
    _addStyles(archive, isInspection: true);

    // word/header1.xml + word/footer1.xml — the running page header and footer
    _addHeaderFooter(archive, doc);

    _reportProgress('Generating content', 0.35);

    // word/document.xml — references images via DrawingML
    _addDocumentXml(archive, doc, images);

    _reportProgress('Compressing', 0.70);

    // Extract archive entries into isolate-safe format and encode off main thread
    final entries = archive.files
        .map((f) => _ArchiveEntry(
            f.name, f.size, Uint8List.fromList(f.content as List<int>)))
        .toList();
    final zipBytes = await compute(_encodeZipIsolate, entries);

    _reportProgress('Saving file', 0.85);

    final docxBytes = Uint8List.fromList(zipBytes);
    final path = await _saveDocx(docxBytes, doc.title);

    _reportProgress('Complete', 1.0);
    AppLogger.d('DocxGen', 'DOCX saved: $path');
    return GeneratedFileResult(path: path, bytes: docxBytes);
  }

  // ═══════════════════════════════════════════════════════════════════
  //  ARCHIVE STRUCTURE
  // ═══════════════════════════════════════════════════════════════════

  void _addContentTypes(Archive archive, _DocxImageBundle images) {
    final buf = StringBuffer()
      ..write('<?xml version="1.0" encoding="UTF-8" standalone="yes"?>')
      ..write(
          '<Types xmlns="http://schemas.openxmlformats.org/package/2006/content-types">')
      ..write(
          '<Default Extension="rels" ContentType="application/vnd.openxmlformats-package.relationships+xml"/>')
      ..write('<Default Extension="xml" ContentType="application/xml"/>');
    if (images.hasPng) {
      buf.write('<Default Extension="png" ContentType="image/png"/>');
    }
    if (images.hasJpeg) {
      buf.write('<Default Extension="jpeg" ContentType="image/jpeg"/>');
    }
    buf
      ..write(
          '<Override PartName="/word/document.xml" ContentType="application/vnd.openxmlformats-officedocument.wordprocessingml.document.main+xml"/>')
      ..write(
          '<Override PartName="/word/styles.xml" ContentType="application/vnd.openxmlformats-officedocument.wordprocessingml.styles+xml"/>')
      ..write(
          '<Override PartName="/word/header1.xml" ContentType="application/vnd.openxmlformats-officedocument.wordprocessingml.header+xml"/>')
      ..write(
          '<Override PartName="/word/footer1.xml" ContentType="application/vnd.openxmlformats-officedocument.wordprocessingml.footer+xml"/>')
      ..write('</Types>');

    final xml = buf.toString();
    archive.addFile(ArchiveFile(
      '[Content_Types].xml',
      utf8.encode(xml).length,
      utf8.encode(xml),
    ));
  }

  void _addRels(Archive archive) {
    const xml = '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
        '<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">'
        '<Relationship Id="rId1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/officeDocument" Target="word/document.xml"/>'
        '</Relationships>';

    archive.addFile(ArchiveFile(
      '_rels/.rels',
      utf8.encode(xml).length,
      utf8.encode(xml),
    ));
  }

  void _addDocumentRels(Archive archive, _DocxImageBundle images) {
    final buf = StringBuffer()
      ..write('<?xml version="1.0" encoding="UTF-8" standalone="yes"?>')
      ..write(
          '<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">')
      ..write(
          '<Relationship Id="rId1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/styles" Target="styles.xml"/>')
      ..write(
          '<Relationship Id="rIdHeader1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/header" Target="header1.xml"/>')
      ..write(
          '<Relationship Id="rIdFooter1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/footer" Target="footer1.xml"/>');
    for (final ref in images.allImages) {
      buf.write('<Relationship Id="${ref.relId}" '
          'Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/image" '
          'Target="${ref.mediaPath}"/>');
    }
    buf.write('</Relationships>');

    final xml = buf.toString();
    archive.addFile(ArchiveFile(
      'word/_rels/document.xml.rels',
      utf8.encode(xml).length,
      utf8.encode(xml),
    ));
  }

  /// Add pre-loaded image files into the word/media/ folder of the ZIP.
  void _addMediaFiles(Archive archive, _DocxImageBundle images) {
    for (final ref in images.allImages) {
      archive.addFile(ArchiveFile(
        'word/${ref.mediaPath}',
        ref.bytes.length,
        ref.bytes,
      ));
    }
  }

  // ═══════════════════════════════════════════════════════════════════
  //  STYLES
  // ═══════════════════════════════════════════════════════════════════

  void _addStyles(Archive archive, {required bool isInspection}) {
    final fontName = isInspection ? 'Noto Sans' : 'Calibri';
    final accentHex = _pdfColorToHex(_config.accentColor);
    // Sub-headers are bold dark text in the home survey report, as in the PDF.
    final subHeaderHex = isInspection ? '333333' : accentHex;

    final buf = StringBuffer();
    buf.write('<?xml version="1.0" encoding="UTF-8" standalone="yes"?>');
    buf.write(
        '<w:styles xmlns:w="http://schemas.openxmlformats.org/wordprocessingml/2006/main">');

    // Default style
    buf.write('<w:docDefaults><w:rPrDefault><w:rPr>');
    buf.write('<w:rFonts w:ascii="$fontName" w:hAnsi="$fontName"/>');
    buf.write('<w:sz w:val="22"/>');
    buf.write('</w:rPr></w:rPrDefault></w:docDefaults>');

    // Normal
    buf.write('<w:style w:type="paragraph" w:styleId="Normal" w:default="1">');
    buf.write('<w:name w:val="Normal"/>');
    buf.write('<w:pPr><w:spacing w:after="120"/></w:pPr>');
    buf.write('</w:style>');

    // Heading 1
    buf.write('<w:style w:type="paragraph" w:styleId="Heading1">');
    buf.write('<w:name w:val="heading 1"/>');
    buf.write('<w:pPr><w:spacing w:before="360" w:after="120"/>');
    buf.write('<w:outlineLvl w:val="0"/></w:pPr>');
    buf.write('<w:rPr><w:b/><w:sz w:val="32"/>');
    buf.write('<w:color w:val="$accentHex"/>');
    buf.write('</w:rPr></w:style>');

    // Heading 2
    buf.write('<w:style w:type="paragraph" w:styleId="Heading2">');
    buf.write('<w:name w:val="heading 2"/>');
    buf.write('<w:pPr><w:spacing w:before="240" w:after="80"/>');
    buf.write('<w:outlineLvl w:val="1"/></w:pPr>');
    buf.write('<w:rPr><w:b/><w:sz w:val="${isInspection ? 24 : 28}"/>');
    buf.write('<w:color w:val="$subHeaderHex"/>');
    buf.write('</w:rPr></w:style>');

    // Heading 3
    buf.write('<w:style w:type="paragraph" w:styleId="Heading3">');
    buf.write('<w:name w:val="heading 3"/>');
    buf.write('<w:pPr><w:spacing w:before="200" w:after="60"/>');
    buf.write('<w:outlineLvl w:val="2"/></w:pPr>');
    buf.write('<w:rPr><w:b/><w:sz w:val="${isInspection ? 22 : 24}"/>');
    buf.write('<w:color w:val="$subHeaderHex"/>');
    buf.write('</w:rPr></w:style>');

    // Table style
    buf.write('<w:style w:type="table" w:styleId="ReportTable">');
    buf.write('<w:name w:val="Report Table"/>');
    buf.write('<w:tblPr>');
    buf.write('<w:tblBorders>');
    buf.write('<w:top w:val="single" w:sz="4" w:space="0" w:color="CCCCCC"/>');
    buf.write('<w:left w:val="single" w:sz="4" w:space="0" w:color="CCCCCC"/>');
    buf.write(
        '<w:bottom w:val="single" w:sz="4" w:space="0" w:color="CCCCCC"/>');
    buf.write(
        '<w:right w:val="single" w:sz="4" w:space="0" w:color="CCCCCC"/>');
    buf.write(
        '<w:insideH w:val="single" w:sz="4" w:space="0" w:color="CCCCCC"/>');
    buf.write(
        '<w:insideV w:val="single" w:sz="4" w:space="0" w:color="CCCCCC"/>');
    buf.write('</w:tblBorders>');
    // Cell padding: 8pt horizontal (160 twips), 5pt vertical (100 twips)
    buf.write('<w:tblCellMar>');
    buf.write('<w:top w:w="100" w:type="dxa"/>');
    buf.write('<w:left w:w="160" w:type="dxa"/>');
    buf.write('<w:bottom w:w="100" w:type="dxa"/>');
    buf.write('<w:right w:w="160" w:type="dxa"/>');
    buf.write('</w:tblCellMar>');
    buf.write('</w:tblPr></w:style>');

    buf.write('</w:styles>');

    final xml = buf.toString();
    archive.addFile(ArchiveFile(
      'word/styles.xml',
      utf8.encode(xml).length,
      utf8.encode(xml),
    ));
  }

  // ═══════════════════════════════════════════════════════════════════
  //  DOCUMENT BODY
  // ═══════════════════════════════════════════════════════════════════

  void _addDocumentXml(
      Archive archive, ReportDocument doc, _DocxImageBundle images) {
    final buf = StringBuffer();
    buf.write('<?xml version="1.0" encoding="UTF-8" standalone="yes"?>');
    buf.write('<w:document'
        ' xmlns:w="http://schemas.openxmlformats.org/wordprocessingml/2006/main"'
        ' xmlns:r="http://schemas.openxmlformats.org/officeDocument/2006/relationships"'
        ' xmlns:wp="http://schemas.openxmlformats.org/drawingml/2006/wordprocessingDrawing"'
        ' xmlns:a="http://schemas.openxmlformats.org/drawingml/2006/main"'
        ' xmlns:pic="http://schemas.openxmlformats.org/drawingml/2006/picture">');
    buf.write('<w:body>');

    final dateFormat = DateFormat('d MMMM yyyy');

    // Title / Header
    _writeHeader(buf, doc, dateFormat, images.logo);

    // AI Executive Summary (if present)
    if (doc.aiExecutiveSummary != null && doc.aiExecutiveSummary!.isNotEmpty) {
      _writeMainHeading(buf, doc, 'Executive Summary');
      _writeAiNarrativeParagraph(buf, doc.aiExecutiveSummary!);
    }

    // Sections
    for (final section in doc.sections) {
      _writeMainHeading(
        buf,
        doc,
        section.title,
        color: PdfSharedUtils.sectionColor(section.key, _config.accentColor),
        // The first page already ended with a page break. The valuation report flows on
        // from section to section, as the client's sample does.
        newPage: doc.reportType == ReportType.inspection &&
            (section != doc.sections.first ||
                (doc.aiExecutiveSummary?.isNotEmpty ?? false)),
      );
      var accommodationWritten = false;
      if (doc.reportType == ReportType.valuation &&
          section.key.trim().toUpperCase() == 'D' &&
          doc.accommodationSchedule.isNotEmpty) {
        _writeAccommodationSchedule(buf, doc.accommodationSchedule);
        accommodationWritten = true;
      }

      final subLabels = PdfSharedUtils.printsSubLabels(
        doc.reportType == ReportType.inspection,
        section.key,
      );
      final dashLabels = PdfSharedUtils.printsDashLabels(section.key);
      final sideBarHex = PdfSharedUtils.printsSideBar(
        doc.reportType == ReportType.inspection,
        section.key,
      )
          ? _pdfColorToHex(
              PdfSharedUtils.sectionColor(section.key, _config.accentColor))
          : null;

      // AI section narrative (if present)
      final aiNarrative = doc.aiSectionNarratives[section.key];
      if (aiNarrative != null && aiNarrative.isNotEmpty) {
        _writeAiNarrativeParagraph(buf, aiNarrative);
      }

      for (final screen in section.screens) {
        // See PDF renderer: valuation room counts are rendered only in the
        // structured accommodation schedule, never as a raw field table.
        if (doc.reportType == ReportType.valuation &&
            (screen.screenId == 'no_of_rooms' ||
                screen.screenId.startsWith('activity_no_of_rooms'))) {
          continue;
        }
        if (section.key.trim().toUpperCase() == 'D' &&
            !accommodationWritten &&
            screen.screenId == 'group_construction_2' &&
            doc.accommodationSchedule.isNotEmpty) {
          _writeAccommodationSchedule(buf, doc.accommodationSchedule);
          accommodationWritten = true;
        }
        if (screen.isMergedGroup) {
          // ── Merged group (e.g. "E1 Chimney") — flowing paragraphs ──
          _writeHeading(buf, screen.title, 'Heading2', barHex: sideBarHex);

          if (screen.phrases.isNotEmpty && _config.includePhrases) {
            _writePhrases(
              buf,
              screen.phrases,
              subLabels: subLabels,
              dashLabels: dashLabels,
              ratingBarHex: sideBarHex,
            );
          }
        } else if (doc.reportType == ReportType.valuation) {
          _writeValuationElement(buf, screen, includePhrases: _config.includePhrases);
        } else {
          // ── Individual screen ──
          _writeHeading(buf, screen.title, 'Heading3', barHex: sideBarHex);

          // Suppress field table when phrases exist — the phrases already
          // express the data in professional surveyor language.
          if (screen.phrases.isNotEmpty && _config.includePhrases) {
            _writePhrases(
              buf,
              screen.phrases,
              subLabels: subLabels,
              dashLabels: dashLabels,
              ratingBarHex: sideBarHex,
            );
          } else if (screen.fields.isNotEmpty) {
            _writeFieldsTable(buf, screen.fields);
          }
        }

        // Surveyor's custom note
        if (screen.userNote.isNotEmpty) {
          _writeSurveyorNote(buf, screen.userNote);
        }
      }
      if (section.key.trim().toUpperCase() == 'D' &&
          !accommodationWritten &&
          doc.accommodationSchedule.isNotEmpty) {
        _writeAccommodationSchedule(buf, doc.accommodationSchedule);
      }
    }

    // FBS Valuation Matrix: typed by the surveyor, blank until then.
    if (doc.reportType == ReportType.valuation && doc.valuationMatrix.isNotEmpty) {
      _writeValuationMatrix(buf, doc.valuationMatrix);
    }

    // AI Disclaimer
    if (doc.hasAiContent && doc.aiDisclaimer != null) {
      buf.write('<w:p/>'); // blank line
      _writeStyledParagraph(buf, doc.aiDisclaimer!,
          fontSize: 16, color: '888888');
    }

    // Professional Observations & Recommendations
    if (_config.includeRecommendations && doc.hasRecommendations) {
      _writeRecommendationsSection(buf, doc.recommendationItems);
    }

    // Signatures section — embeds signature images when available
    if (_config.includeSignatures && doc.signatures.isNotEmpty) {
      _writeMainHeading(buf, doc, 'Signatures', newPage: true, color: _closingBarColor(doc));
      var sigImgId = 1;
      for (final sig in doc.signatures) {
        final imgRef = images.signatureLookup[sig.filePath];
        if (imgRef != null) {
          _writeInlineImage(buf, imgRef, sigImgId++);
        }
        _writeParagraph(buf,
            '${sig.signerName} (${sig.signerRole}) - ${dateFormat.format(sig.signedAt)}');
      }
    }

    // Property photos section
    if (_config.includePhotos && images.photoImages.isNotEmpty) {
      // Page break before photos
      buf.write('<w:p><w:r><w:br w:type="page"/></w:r></w:p>');
      _writeMainHeading(buf, doc, 'Property Photos', color: _closingBarColor(doc));
      var photoImgId = 1000; // Offset to avoid signature ID collisions
      for (final imgRef in images.photoImages) {
        _writeInlineImage(buf, imgRef, photoImgId++);
        buf.write('<w:p/>'); // spacing between photos
      }
    }

    buf.write('<w:sectPr>');
    buf.write('<w:headerReference w:type="default" r:id="rIdHeader1"/>');
    buf.write('<w:footerReference w:type="default" r:id="rIdFooter1"/>');
    buf.write('<w:pgSz w:w="11906" w:h="16838"/>');
    buf.write('<w:pgMar w:top="1200" w:right="1134" w:bottom="1000" w:left="1134" '
        'w:header="500" w:footer="400" w:gutter="0"/>');
    buf.write('<w:titlePg/>'); // no running header on the first page
    buf.write('</w:sectPr>');

    buf.write('</w:body></w:document>');

    final xml = buf.toString();
    archive.addFile(ArchiveFile(
      'word/document.xml',
      utf8.encode(xml).length,
      utf8.encode(xml),
    ));
  }

  /// One element of the valuation report (client sample, 13 Nov 2026): a two-column box with the
  /// element name in a shaded left cell and its sentences on the right.
  void _writeValuationElement(StringBuffer buf, ReportScreen screen, {required bool includePhrases}) {
    const border = '<w:top w:val="single" w:sz="8" w:space="0" w:color="595959"/>'
        '<w:left w:val="single" w:sz="8" w:space="0" w:color="595959"/>'
        '<w:bottom w:val="single" w:sz="8" w:space="0" w:color="595959"/>'
        '<w:right w:val="single" w:sz="8" w:space="0" w:color="595959"/>';
    final paragraphs = <String>[];
    if (includePhrases && screen.phrases.isNotEmpty) {
      paragraphs.addAll(screen.phrases);
    } else {
      for (final f in screen.fields) {
        if (f.displayValue.isNotEmpty) paragraphs.add('${f.label}: ${f.displayValue}');
      }
    }
    if (paragraphs.isEmpty) return;
    buf.write('<w:tbl><w:tblPr>${_fullWidthTable(120)}<w:tblBorders>$border'
        '<w:insideH w:val="single" w:sz="8" w:space="0" w:color="595959"/>'
        '<w:insideV w:val="single" w:sz="8" w:space="0" w:color="595959"/></w:tblBorders>'
        '<w:tblCellMar><w:top w:w="80" w:type="dxa"/><w:left w:w="140" w:type="dxa"/>'
        '<w:bottom w:w="40" w:type="dxa"/><w:right w:w="140" w:type="dxa"/></w:tblCellMar></w:tblPr>'
        '<w:tblGrid><w:gridCol w:w="2400"/><w:gridCol w:w="7238"/></w:tblGrid>');
    buf.write('<w:tr><w:trPr><w:cantSplit/></w:trPr>');
    buf.write('<w:tc><w:tcPr><w:tcW w:w="2400" w:type="dxa"/><w:shd w:val="clear" w:color="auto" w:fill="EAF1F4"/>'
        '<w:vAlign w:val="center"/></w:tcPr><w:p><w:pPr><w:spacing w:after="0"/></w:pPr>'
        '<w:r><w:rPr><w:b/><w:color w:val="24566A"/><w:sz w:val="18"/></w:rPr>'
        '<w:t xml:space="preserve">${_escapeXml(screen.title)}</w:t></w:r></w:p></w:tc>');
    buf.write('<w:tc><w:tcPr><w:tcW w:w="7238" w:type="dxa"/></w:tcPr>');
    for (final text in paragraphs) {
      // The sample report prints the lead words of the two Limitations notes in bold.
      final lead = screen.screenId == 'val_limitations'
          ? const ['No inspection restrictions:', 'Restricted access:'].where(text.startsWith).firstOrNull
          : null;
      buf.write('<w:p><w:pPr><w:spacing w:after="80"/><w:jc w:val="both"/></w:pPr>');
      if (lead != null) {
        buf.write('<w:r><w:rPr><w:b/><w:sz w:val="18"/></w:rPr><w:t xml:space="preserve">${_escapeXml(lead)} </w:t></w:r>');
      }
      buf.write('<w:r><w:rPr><w:sz w:val="18"/></w:rPr><w:t xml:space="preserve">'
          '${_escapeXml(lead == null ? text : text.substring(lead.length).trimLeft())}</w:t></w:r></w:p>');
    }
    buf.write('</w:tc></w:tr></w:tbl>');
    buf.write('<w:p><w:pPr><w:spacing w:before="0" w:after="0" w:line="60" w:lineRule="exact"/></w:pPr></w:p>');
  }

  void _writeHeader(
    StringBuffer buf,
    ReportDocument doc,
    DateFormat fmt,
    _DocxImageRef? logo,
  ) {
    _writeCover(buf, doc, fmt, logo);
  }

  /// Main section header: coloured banner in the home survey report.
  /// Signatures and Property Photos: the valuation sample uses 24566A, the home survey the accent.
  PdfColor? _closingBarColor(ReportDocument doc) => doc.reportType == ReportType.valuation
      ? PdfSharedUtils.valuationSectionColors['valuation_completion']
      : null;

  void _writeMainHeading(
    StringBuffer buf,
    ReportDocument doc,
    String text, {
    PdfColor? color,
    bool newPage = false,
  }) {
    if (newPage) {
      // A near-zero-height paragraph, so the banner sits at the top of the page.
      buf.write('<w:p><w:pPr><w:pageBreakBefore/>'
          '<w:spacing w:before="0" w:after="0" w:line="20" w:lineRule="exact"/></w:pPr></w:p>');
    }
    final fill = _pdfColorToHex(color ?? _config.accentColor);
    buf.write('<w:tbl><w:tblPr>${_fullWidthTable(108)}<w:tblCellMar>');
    buf.write('<w:top w:w="80" w:type="dxa"/><w:left w:w="160" w:type="dxa"/>');
    buf.write('<w:bottom w:w="80" w:type="dxa"/><w:right w:w="160" w:type="dxa"/>');
    buf.write('</w:tblCellMar></w:tblPr><w:tblGrid><w:gridCol w:w="9638"/></w:tblGrid>');
    buf.write('<w:tr><w:tc><w:tcPr><w:tcW w:w="9638" w:type="dxa"/>');
    buf.write('<w:shd w:val="clear" w:color="auto" w:fill="$fill"/></w:tcPr>');
    buf.write('<w:p><w:pPr><w:pStyle w:val="Heading1"/><w:keepNext/><w:spacing w:before="0" w:after="0"/></w:pPr>');
    buf.write('<w:r><w:rPr><w:b/><w:color w:val="FFFFFF"/><w:sz w:val="28"/></w:rPr>');
    buf.write('<w:t xml:space="preserve">${_escapeXml(text)}</w:t></w:r></w:p>');
    buf.write('</w:tc></w:tr></w:tbl>');
    buf.write('<w:p><w:pPr><w:keepNext/><w:spacing w:after="60"/></w:pPr></w:p>');
  }

  void _addHeaderFooter(Archive archive, ReportDocument doc) {
    final accentHex = _pdfColorToHex(_config.accentColor);
    final reportLabel = doc.reportType == ReportType.inspection
        ? '${doc.surveyMeta.reportLevel} Report'
        : 'Property Valuation Report';
    const namespaces = 'xmlns:w="http://schemas.openxmlformats.org/wordprocessingml/2006/main"';
    const tabs = '<w:tabs><w:tab w:val="center" w:pos="4819"/><w:tab w:val="right" w:pos="9638"/></w:tabs>';
    String run(String text, {bool bold = false, String color = '333333'}) =>
        '<w:r><w:rPr>${bold ? '<w:b/>' : ''}<w:color w:val="$color"/><w:sz w:val="16"/></w:rPr>'
        '<w:t xml:space="preserve">${_escapeXml(text)}</w:t></w:r>';
    const tab = '<w:r><w:tab/></w:r>';
    const small = '<w:rPr><w:color w:val="333333"/><w:sz w:val="16"/></w:rPr>';
    String plain(String text) =>
        '<w:r>$small<w:t xml:space="preserve">$text</w:t></w:r>';
    String field(String name) =>
        '<w:r>$small<w:fldChar w:fldCharType="begin"/></w:r>'
        '<w:r>$small<w:instrText xml:space="preserve"> $name </w:instrText></w:r>'
        '<w:r>$small<w:fldChar w:fldCharType="separate"/></w:r>'
        '<w:r>$small<w:t>1</w:t></w:r>'
        '<w:r>$small<w:fldChar w:fldCharType="end"/></w:r>';

    final header = '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
        '<w:hdr $namespaces><w:p><w:pPr>$tabs'
        '<w:pBdr><w:bottom w:val="single" w:sz="4" w:space="4" w:color="$accentHex"/></w:pBdr>'
        '</w:pPr>'
        '${run(reportLabel, bold: true, color: accentHex)}$tab'
        '${run(doc.reportType == ReportType.valuation && (doc.surveyMeta.jobRef ?? '').trim().isNotEmpty ? 'Valuation - ${doc.surveyMeta.jobRef!.trim()}' : doc.surveyMeta.title)}$tab'
        '${run(_config.companyName)}'
        '</w:p></w:hdr>';
    final footer = '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
        '<w:ftr $namespaces><w:p><w:pPr>$tabs'
        '<w:pBdr><w:top w:val="single" w:sz="4" w:space="4" w:color="$accentHex"/></w:pBdr>'
        '</w:pPr>'
        '${run('Generated by SurveyScriber')}$tab'
        '${run(_config.reportCompanyName.trim())}$tab'
        '${plain('Page ')}${field('PAGE')}${plain(' of ')}${field('NUMPAGES')}'
        '</w:p></w:ftr>';

    for (final (name, xml) in [('word/header1.xml', header), ('word/footer1.xml', footer)]) {
      final bytes = utf8.encode(xml);
      archive.addFile(ArchiveFile(name, bytes.length, bytes));
    }
  }

  /// The section's colour bar on the text margin. Paragraphs in a row with the
  /// same bar draw as one unbroken line.
  static String _sideBarProps(String hex) =>
      '<w:pBdr><w:left w:val="single" w:sz="24" w:space="4" w:color="$hex"/></w:pBdr>'
      '<w:ind w:left="140"/>';

  void _writeHeading(
    StringBuffer buf,
    String text,
    String style, {
    String? barHex,
  }) {
    final bar = barHex == null ? '' : '<w:keepNext/>${_sideBarProps(barHex)}';
    buf.write('<w:p><w:pPr><w:pStyle w:val="$style"/>$bar</w:pPr>');
    buf.write('<w:r><w:t xml:space="preserve">');
    buf.write(_escapeXml(text));
    buf.write('</w:t></w:r></w:p>');
  }

  static const String _boldLegalReference = 'Control of Asbestos Regulations 2012';

  /// First page of the report: same layout as the PDF cover.
  void _writeCover(
    StringBuffer buf,
    ReportDocument doc,
    DateFormat fmt,
    _DocxImageRef? logo,
  ) {
    final meta = doc.surveyMeta;
    final company = _config.reportCompanyName.trim();
    final isInspection = doc.reportType == ReportType.inspection;

    _writeBanner(
      buf,
      fillHex: null,
      textHex: '333333',
      logo: logo,
      lines: [
        if (company.isNotEmpty) (text: company, size: 40, bold: true),
        (
          text: isInspection ? 'Home Buyer Report' : 'Property Valuation Report',
          size: company.isEmpty ? 56 : 32,
          bold: true,
        ),
        if (isInspection)
          (
            text: meta.reportLevel,
            size: 28,
            bold: false,
          ),
      ],
    );

    buf.write('<w:p><w:pPr><w:spacing w:before="480" w:after="120"/></w:pPr></w:p>');
    if (isInspection) {
      _writeCenteredText(buf, meta.title, size: 36, bold: true, color: '333333');
      if (meta.address != null && meta.address != meta.title) {
        _writeCenteredText(buf, meta.address!, size: 24, color: '999999');
      }
    }
    buf.write('<w:p><w:pPr><w:spacing w:before="240" w:after="120"/></w:pPr></w:p>');

    final rows = <(String, String)>[
      ('Property Address', meta.address ?? meta.title),
      if (meta.clientName != null) ('Client Name', meta.clientName!),
      if (meta.jobRef != null) ('Job Reference', meta.jobRef!),
      if (meta.inspectionDate != null)
        ('Inspection Date', fmt.format(meta.inspectionDate!)),
      (
        'Report Generated',
        DateFormat('d MMMM yyyy, h:mm a').format(doc.generatedAt),
      ),
      if (meta.surveyDuration != null)
        ('Survey Duration', PdfSharedUtils.formatDuration(meta.surveyDuration!)),
    ];

    buf.write('<w:tbl><w:tblPr>${_fullWidthTable(160)}');
    buf.write('<w:tblBorders>');
    for (final side in const ['top', 'left', 'bottom', 'right', 'insideH', 'insideV']) {
      buf.write('<w:$side w:val="single" w:sz="4" w:space="0" w:color="EDEDED"/>');
    }
    buf.write('</w:tblBorders><w:tblCellMar>');
    buf.write('<w:top w:w="100" w:type="dxa"/><w:left w:w="160" w:type="dxa"/>');
    buf.write('<w:bottom w:w="100" w:type="dxa"/><w:right w:w="160" w:type="dxa"/>');
    buf.write('</w:tblCellMar></w:tblPr>');
    buf.write('<w:tblGrid><w:gridCol w:w="3855"/><w:gridCol w:w="5783"/></w:tblGrid>');
    for (var i = 0; i < rows.length; i++) {
      final fill = i.isEven ? 'EDEDED' : 'FFFFFF';
      buf.write('<w:tr>');
      _writeCoverCell(buf, rows[i].$1, width: 3855, fill: fill, bold: true, color: '999999');
      _writeCoverCell(buf, rows[i].$2, width: 5783, fill: fill, color: '212121');
      buf.write('</w:tr>');
    }
    buf.write('</w:tbl>');

    // Page break
    buf.write('<w:p><w:r><w:br w:type="page"/></w:r></w:p>');
  }

  void _writeCoverCell(
    StringBuffer buf,
    String text, {
    required int width,
    required String fill,
    bool bold = false,
    required String color,
  }) {
    buf.write('<w:tc><w:tcPr><w:tcW w:w="$width" w:type="dxa"/>');
    buf.write('<w:shd w:val="clear" w:color="auto" w:fill="$fill"/></w:tcPr>');
    buf.write('<w:p><w:pPr><w:spacing w:after="0"/></w:pPr><w:r><w:rPr>');
    if (bold) buf.write('<w:b/>');
    buf.write('<w:color w:val="$color"/><w:sz w:val="20"/></w:rPr>');
    buf.write('<w:t xml:space="preserve">${_escapeXml(text)}</w:t></w:r></w:p></w:tc>');
  }

  /// Full-width block with centred text; coloured with white text, or (no fill) plain with dark text.
  void _writeBanner(
    StringBuffer buf, {
    required String? fillHex,
    String textHex = 'FFFFFF',
    required List<({String text, int size, bool bold})> lines,
    _DocxImageRef? logo,
  }) {
    // Text stays clear of the logo on both sides, so it keeps to the bar's middle.
    final indent = logo == null ? '' : '<w:ind w:left="1900" w:right="1900"/>';
    buf.write('<w:tbl><w:tblPr>${_fullWidthTable(160)}<w:tblCellMar>');
    buf.write('<w:top w:w="160" w:type="dxa"/><w:left w:w="160" w:type="dxa"/>');
    buf.write('<w:bottom w:w="160" w:type="dxa"/><w:right w:w="160" w:type="dxa"/>');
    buf.write('</w:tblCellMar></w:tblPr><w:tblGrid><w:gridCol w:w="9638"/></w:tblGrid>');
    buf.write('<w:tr><w:tc><w:tcPr><w:tcW w:w="9638" w:type="dxa"/>');
    if (fillHex != null) buf.write('<w:shd w:val="clear" w:color="auto" w:fill="$fillHex"/>');
    buf.write('</w:tcPr>');
    for (final line in lines) {
      buf.write('<w:p><w:pPr><w:spacing w:after="40"/>$indent<w:jc w:val="center"/></w:pPr>');
      if (logo != null && line == lines.first) _writeFloatingLogo(buf, logo);
      buf.write('<w:r><w:rPr>');
      if (line.bold) buf.write('<w:b/>');
      buf.write('<w:color w:val="$textHex"/><w:sz w:val="${line.size}"/></w:rPr>');
      buf.write('<w:t xml:space="preserve">${_escapeXml(line.text)}</w:t></w:r></w:p>');
    }
    buf.write('</w:tc></w:tr></w:tbl>');
  }

  /// The logo at the left end of the bar, over the fill. The text does not wrap
  /// around it.
  void _writeFloatingLogo(StringBuffer buf, _DocxImageRef ref) {
    // Centred against a three-line bar, whose inner height is about 66 pt.
    final top = ((838200 - ref.heightEmu) / 2).round().clamp(0, 838200);
    buf.write('<w:r><w:drawing>');
    buf.write('<wp:anchor distT="0" distB="0" distL="0" distR="0" simplePos="0" '
        'relativeHeight="1" behindDoc="0" locked="0" layoutInCell="1" allowOverlap="1">');
    buf.write('<wp:simplePos x="0" y="0"/>');
    buf.write('<wp:positionH relativeFrom="column"><wp:posOffset>0</wp:posOffset></wp:positionH>');
    buf.write('<wp:positionV relativeFrom="paragraph"><wp:posOffset>$top</wp:posOffset></wp:positionV>');
    buf.write('<wp:extent cx="${ref.widthEmu}" cy="${ref.heightEmu}"/>');
    buf.write('<wp:wrapNone/>');
    _writeDrawingBody(buf, ref, _logoDocPrId);
    buf.write('</wp:anchor></w:drawing></w:r>');
  }

  void _writeCenteredText(
    StringBuffer buf,
    String text, {
    required int size,
    bool bold = false,
    required String color,
  }) {
    buf.write('<w:p><w:pPr><w:jc w:val="center"/></w:pPr><w:r><w:rPr>');
    if (bold) buf.write('<w:b/>');
    buf.write('<w:color w:val="$color"/><w:sz w:val="$size"/></w:rPr>');
    buf.write('<w:t xml:space="preserve">${_escapeXml(text)}</w:t></w:r></w:p>');
  }

  static const String _mergedSubheadingPrefix = '[[SUBHEADING]] ';

  /// Body text of a screen. The sub-heading marker is the report builder's own
  /// and never reaches the page; a sub-heading with no text under it is dropped.
  void _writePhrases(
    StringBuffer buf,
    List<String> phrases, {
    bool subLabels = false,
    bool dashLabels = false,
    String? ratingBarHex,
  }) {
    for (var i = 0; i < phrases.length; i++) {
      final phrase = phrases[i];
      if (!phrase.startsWith(_mergedSubheadingPrefix)) {
        _writeParagraph(
          buf,
          phrase,
          subLabels: subLabels,
          dashLabels: dashLabels,
          ratingBarHex: ratingBarHex,
        );
        continue;
      }
      final hasText = i + 1 < phrases.length &&
          !phrases[i + 1].startsWith(_mergedSubheadingPrefix);
      final title = phrase.substring(_mergedSubheadingPrefix.length).trim();
      if (hasText && title.isNotEmpty) _writeHeading(buf, title, 'Heading3');
    }
  }

  void _writeParagraph(
    StringBuffer buf,
    String text, {
    bool subLabels = false,
    bool dashLabels = false,
    String? ratingBarHex,
  }) {
    if (PdfSharedUtils.conditionRatingLine.hasMatch(text.trim())) {
      // Stays on one page with the text below it.
      final bar = ratingBarHex == null ? '' : _sideBarProps(ratingBarHex);
      buf.write('<w:p><w:pPr><w:keepNext/>$bar</w:pPr>');
      _writeBoldRun(buf, text);
      buf.write('</w:p>');
      return;
    }
    buf.write('<w:p>');
    var cursor = 0;
    if (subLabels) {
      for (final label in PdfSharedUtils.subLabelRanges(
        text,
        dashLabels: dashLabels,
      )) {
        _writeTextBetweenLabels(buf, text.substring(cursor, label.start));
        _writeBoldRun(buf, text.substring(label.start, label.end));
        cursor = label.end;
      }
      _writeTextBetweenLabels(buf, text.substring(cursor));
    } else {
      _writeBodyRuns(buf, text);
    }
    buf.write('</w:p>');
  }

  /// [_escapeXml] trims its text, so the space beside a label is written itself.
  void _writeTextBetweenLabels(StringBuffer buf, String text) {
    const space = '<w:r><w:t xml:space="preserve"> </w:t></w:r>';
    final core = text.trim();
    if (text.isNotEmpty && text.trimLeft() != text) buf.write(space);
    _writeBodyRuns(buf, core);
    if (core.isNotEmpty && text.trimRight() != text) buf.write(space);
  }

  void _writeBoldRun(StringBuffer buf, String text) {
    buf.write('<w:r><w:rPr><w:b/></w:rPr><w:t xml:space="preserve">');
    buf.write(_escapeXml(text));
    buf.write('</w:t></w:r>');
  }

  void _writeBodyRuns(StringBuffer buf, String text) {
    // The legal reference is bold in the client PDF.
    final parts = text.split(_boldLegalReference);
    for (var i = 0; i < parts.length; i++) {
      if (parts[i].isNotEmpty) {
        buf.write('<w:r><w:t xml:space="preserve">');
        buf.write(_escapeXml(parts[i]));
        buf.write('</w:t></w:r>');
      }
      if (i < parts.length - 1) _writeBoldRun(buf, _boldLegalReference);
    }
  }

  void _writeStyledParagraph(
    StringBuffer buf,
    String text, {
    int fontSize = 22,
    bool bold = false,
    String? color,
  }) {
    buf.write('<w:p><w:r><w:rPr>');
    buf.write('<w:sz w:val="${fontSize}"/>');
    if (bold) buf.write('<w:b/>');
    if (color != null) buf.write('<w:color w:val="$color"/>');
    buf.write('</w:rPr><w:t xml:space="preserve">');
    buf.write(_escapeXml(text));
    buf.write('</w:t></w:r></w:p>');
  }

  void _writeBulletParagraph(StringBuffer buf, String text) {
    buf.write('<w:p><w:pPr>');
    buf.write('<w:ind w:left="720" w:hanging="360"/>');
    buf.write('</w:pPr>');
    buf.write('<w:r><w:t xml:space="preserve">\u2022 ');
    buf.write(_escapeXml(text));
    buf.write('</w:t></w:r></w:p>');
  }

  /// Write a surveyor's custom note with bold prefix and italic body.
  void _writeSurveyorNote(StringBuffer buf, String note) {
    buf.write(
        '<w:p><w:pPr><w:shd w:val="clear" w:color="auto" w:fill="E3F2FD"/></w:pPr>');
    // Bold prefix
    buf.write('<w:r><w:rPr><w:b/><w:sz w:val="20"/></w:rPr>');
    buf.write("<w:t xml:space=\"preserve\">Surveyor's Note: </w:t></w:r>");
    // Italic body
    buf.write('<w:r><w:rPr><w:i/><w:sz w:val="20"/></w:rPr>');
    buf.write('<w:t xml:space="preserve">');
    buf.write(_escapeXml(note));
    buf.write('</w:t></w:r></w:p>');
  }

  /// Write an inline image using OOXML DrawingML markup.
  ///
  /// The image must already be added to the ZIP at `word/{ref.mediaPath}`
  /// and its relationship must exist in `word/_rels/document.xml.rels`.
  void _writeInlineImage(StringBuffer buf, _DocxImageRef ref, int docPrId) {
    buf.write('<w:p><w:r><w:drawing>');
    buf.write('<wp:inline distT="0" distB="0" distL="0" distR="0">');
    buf.write('<wp:extent cx="${ref.widthEmu}" cy="${ref.heightEmu}"/>');
    _writeDrawingBody(buf, ref, docPrId);
    buf.write('</wp:inline>');
    buf.write('</w:drawing></w:r></w:p>');
  }

  void _writeDrawingBody(StringBuffer buf, _DocxImageRef ref, int docPrId) {
    buf.write('<wp:docPr id="$docPrId" name="Image $docPrId"/>');
    buf.write('<wp:cNvGraphicFramePr>');
    buf.write('<a:graphicFrameLocks noChangeAspect="1"/>');
    buf.write('</wp:cNvGraphicFramePr>');
    buf.write('<a:graphic>');
    buf.write(
        '<a:graphicData uri="http://schemas.openxmlformats.org/drawingml/2006/picture">');
    buf.write('<pic:pic>');
    buf.write('<pic:nvPicPr>');
    buf.write('<pic:cNvPr id="$docPrId" name="Image $docPrId"/>');
    buf.write('<pic:cNvPicPr/>');
    buf.write('</pic:nvPicPr>');
    buf.write('<pic:blipFill>');
    buf.write('<a:blip r:embed="${ref.relId}"/>');
    buf.write('<a:stretch><a:fillRect/></a:stretch>');
    buf.write('</pic:blipFill>');
    buf.write('<pic:spPr>');
    buf.write('<a:xfrm>');
    buf.write('<a:off x="0" y="0"/>');
    buf.write('<a:ext cx="${ref.widthEmu}" cy="${ref.heightEmu}"/>');
    buf.write('</a:xfrm>');
    buf.write('<a:prstGeom prst="rect"><a:avLst/></a:prstGeom>');
    buf.write('</pic:spPr>');
    buf.write('</pic:pic>');
    buf.write('</a:graphicData>');
    buf.write('</a:graphic>');
  }

  void _writeAiNarrativeParagraph(
    StringBuffer buf,
    String narrative,
  ) {
    final accentHex = _pdfColorToHex(_config.accentColor);

    // AI label
    buf.write('<w:p><w:r><w:rPr>');
    buf.write('<w:sz w:val="16"/>');
    buf.write('<w:i/>');
    buf.write('<w:color w:val="$accentHex"/>');
    buf.write(
        '</w:rPr><w:t xml:space="preserve">AI-Generated Narrative</w:t></w:r></w:p>');

    // Narrative text — split by newlines for proper paragraphing
    final paragraphs = narrative.split('\n').where((p) => p.trim().isNotEmpty);
    for (final para in paragraphs) {
      buf.write('<w:p><w:pPr>');
      buf.write('<w:ind w:left="240"/>');
      buf.write('<w:pBdr><w:left w:val="single" w:sz="12" w:space="8" '
          'w:color="$accentHex"/></w:pBdr>');
      buf.write('</w:pPr>');
      buf.write('<w:r><w:rPr><w:sz w:val="18"/></w:rPr>');
      buf.write('<w:t xml:space="preserve">');
      buf.write(_escapeXml(para.trim()));
      buf.write('</w:t></w:r></w:p>');
    }
  }

  void _writeRecommendationsSection(
    StringBuffer buf,
    List<ReportRecommendationItem> items,
  ) {
    _writeHeading(
        buf, 'Professional Observations & Recommendations', 'Heading1');

    // Group by category
    final grouped = <String, List<ReportRecommendationItem>>{};
    for (final item in items) {
      grouped.putIfAbsent(item.category, () => []).add(item);
    }

    for (final entry in grouped.entries) {
      _writeHeading(buf, entry.key, 'Heading2');

      // Table: Severity | Screen | Observation | Recommendation
      buf.write('<w:tbl>');
      buf.write('<w:tblPr>');
      buf.write('<w:tblStyle w:val="ReportTable"/>');
      buf.write('<w:tblW w:w="5000" w:type="pct"/>');
      buf.write('</w:tblPr>');

      buf.write('<w:tblGrid>');
      buf.write('<w:gridCol w:w="1200"/>');
      buf.write('<w:gridCol w:w="2200"/>');
      buf.write('<w:gridCol w:w="2800"/>');
      buf.write('<w:gridCol w:w="3800"/>');
      buf.write('</w:tblGrid>');

      // Header row
      buf.write('<w:tr>');
      _writeTableCell(buf, 'Severity', bold: true, shading: 'E0F2F1');
      _writeTableCell(buf, 'Screen', bold: true, shading: 'E0F2F1');
      _writeTableCell(buf, 'Observation', bold: true, shading: 'E0F2F1');
      _writeTableCell(buf, 'Recommendation', bold: true, shading: 'E0F2F1');
      buf.write('</w:tr>');

      // Data rows
      for (var i = 0; i < entry.value.length; i++) {
        final item = entry.value[i];
        final rowShading = i.isOdd ? 'F5F5F5' : null;
        buf.write('<w:tr>');
        _writeRecommendationSeverityCell(buf, item.severity,
            shading: rowShading);
        _writeTableCell(buf, item.screenTitle, shading: rowShading);
        _writeTableCell(buf, item.reason, shading: rowShading);
        _writeTableCell(buf, item.suggestedText, shading: rowShading);
        buf.write('</w:tr>');
      }

      buf.write('</w:tbl>');
      buf.write('<w:p/>'); // space after table
    }

    // Footer
    _writeStyledParagraph(buf, 'Based on RICS Home Survey Standard guidelines.',
        fontSize: 16, color: '888888');
  }

  void _writeRecommendationSeverityCell(
    StringBuffer buf,
    String severity, {
    String? shading,
  }) {
    final color = switch (severity) {
      'High' => 'C62828',
      'Moderate' => 'E65100',
      _ => '1565C0',
    };
    buf.write('<w:tc>');
    if (shading != null) {
      buf.write(
          '<w:tcPr><w:shd w:val="clear" w:color="auto" w:fill="$shading"/></w:tcPr>');
    }
    buf.write('<w:p><w:r><w:rPr><w:b/><w:color w:val="$color"/></w:rPr>');
    buf.write('<w:t xml:space="preserve">');
    buf.write(_escapeXml(severity));
    buf.write('</w:t></w:r></w:p></w:tc>');
  }

  void _writeFieldsTable(
    StringBuffer buf,
    List<ReportField> fields,
  ) {
    buf.write('<w:tbl>');
    buf.write('<w:tblPr>');
    buf.write('<w:tblStyle w:val="ReportTable"/>');
    buf.write('<w:tblW w:w="5000" w:type="pct"/>');
    buf.write('</w:tblPr>');

    // Column widths
    buf.write('<w:tblGrid>');
    buf.write('<w:gridCol w:w="3500"/>');
    buf.write('<w:gridCol w:w="5500"/>');
    buf.write('</w:tblGrid>');

    for (var i = 0; i < fields.length; i++) {
      final field = fields[i];
      final shadingHex = i.isOdd ? 'F5F5F5' : null;

      buf.write('<w:tr>');

      // Label cell
      _writeTableCell(buf, field.label, bold: true, shading: shadingHex);

      // Value cell
      final displayVal = field.displayValue.isEmpty ? '-' : field.displayValue;
      _writeTableCell(buf, displayVal, shading: shadingHex);

      buf.write('</w:tr>');
    }

    buf.write('</w:tbl>');
    // Space after table
    buf.write('<w:p/>');
  }

  void _writeAccommodationSchedule(
    StringBuffer buf,
    List<AccommodationScheduleRow> rows,
  ) {
    if (rows.isEmpty) return;
    _writeHeading(buf, 'Accommodation', 'Heading2');

    const widths = <int>[1500, 850, 750, 1000, 650, 850, 800, 950, 1650];
    const headers = <String>[
      'Floor',
      'Living',
      'Beds',
      'Bath / shower',
      'WC',
      'Kitchen',
      'Utility',
      'Conservatory',
      'Other',
    ];

    buf.write('<w:tbl>');
    buf.write('<w:tblPr>');
    buf.write('<w:tblStyle w:val="ReportTable"/>');
    buf.write('<w:tblW w:w="9000" w:type="dxa"/>');
    buf.write('<w:tblLayout w:type="fixed"/>');
    buf.write('</w:tblPr>');
    buf.write('<w:tblGrid>');
    for (final width in widths) {
      buf.write('<w:gridCol w:w="$width"/>');
    }
    buf.write('</w:tblGrid>');

    buf.write('<w:tr><w:trPr><w:tblHeader/></w:trPr>');
    for (var i = 0; i < headers.length; i++) {
      _writeAccommodationCell(
        buf,
        headers[i],
        widths[i],
        bold: true,
        shading: 'E3F2FD',
      );
    }
    buf.write('</w:tr>');

    for (var rowIndex = 0; rowIndex < rows.length; rowIndex++) {
      final row = rows[rowIndex];
      final values = <String>[
        row.floor,
        row.livingRooms,
        row.bedrooms,
        row.bathOrShowerRooms,
        row.separateToilets,
        row.kitchens,
        row.utilityRooms,
        row.conservatories,
        row.otherRooms,
      ];
      final shading = rowIndex.isOdd ? 'F7F9FB' : null;
      buf.write('<w:tr>');
      for (var i = 0; i < values.length; i++) {
        _writeAccommodationCell(
          buf,
          values[i].isEmpty ? '-' : values[i],
          widths[i],
          bold: i == 0,
          shading: shading,
        );
      }
      buf.write('</w:tr>');
    }
    buf.write('</w:tbl><w:p/>');
  }

  void _writeValuationMatrix(StringBuffer buf, List<List<String>> rows) {
    const headers = ValuationMatrix.headers;
    const widths = <int>[1500, 1250, 1250, 1250, 1250, 1250, 1250];
    _writeHeading(buf, ValuationMatrix.title, 'Heading2');
    buf.write('<w:tbl><w:tblPr><w:tblStyle w:val="ReportTable"/><w:tblW w:w="9000" w:type="dxa"/>');
    buf.write('<w:tblLayout w:type="fixed"/>');
    buf.write('<w:tblCellMar><w:top w:w="40" w:type="dxa"/><w:left w:w="80" w:type="dxa"/>');
    buf.write('<w:bottom w:w="40" w:type="dxa"/><w:right w:w="80" w:type="dxa"/></w:tblCellMar></w:tblPr><w:tblGrid>');
    for (final w in widths) {
      buf.write('<w:gridCol w:w="$w"/>');
    }
    buf.write('</w:tblGrid>');
    void cell(String text, int width, {bool bold = false, bool centre = true, String? shading}) {
      buf.write('<w:tc><w:tcPr><w:tcW w:w="$width" w:type="dxa"/>');
      if (shading != null) buf.write('<w:shd w:val="clear" w:color="auto" w:fill="$shading"/>');
      buf.write('<w:vAlign w:val="center"/></w:tcPr><w:p><w:pPr><w:spacing w:before="0" w:after="0"/>');
      buf.write(centre ? '<w:jc w:val="center"/>' : '<w:jc w:val="left"/>');
      buf.write('</w:pPr><w:r><w:rPr>');
      if (bold) buf.write('<w:b/><w:color w:val="24566A"/>');
      buf.write('<w:sz w:val="16"/></w:rPr><w:t xml:space="preserve">');
      buf.write(_escapeXml(text));
      buf.write('</w:t></w:r></w:p></w:tc>');
    }

    buf.write('<w:tr><w:trPr><w:tblHeader/></w:trPr>');
    for (var i = 0; i < headers.length; i++) {
      cell(headers[i], widths[i], bold: true, centre: i > 0, shading: 'EAF1F4');
    }
    buf.write('</w:tr>');
    for (final row in rows) {
      buf.write('<w:tr><w:trPr><w:trHeight w:val="300"/><w:cantSplit/></w:trPr>');
      cell(row.isEmpty ? '' : row.first, widths[0], bold: true, centre: false);
      for (var c = 1; c < headers.length; c++) {
        cell(c < row.length ? row[c] : '', widths[c]);
      }
      buf.write('</w:tr>');
    }
    buf.write('</w:tbl><w:p/>');
  }

  void _writeAccommodationCell(
    StringBuffer buf,
    String text,
    int width, {
    bool bold = false,
    String? shading,
  }) {
    buf.write('<w:tc><w:tcPr><w:tcW w:w="$width" w:type="dxa"/>');
    if (shading != null) {
      buf.write('<w:shd w:val="clear" w:color="auto" w:fill="$shading"/>');
    }
    buf.write('<w:vAlign w:val="center"/></w:tcPr>');
    buf.write('<w:p><w:pPr><w:jc w:val="center"/></w:pPr><w:r><w:rPr>');
    if (bold) buf.write('<w:b/>');
    buf.write('<w:sz w:val="16"/></w:rPr><w:t xml:space="preserve">');
    buf.write(_escapeXml(text));
    buf.write('</w:t></w:r></w:p></w:tc>');
  }

  void _writeTableCell(
    StringBuffer buf,
    String text, {
    bool bold = false,
    String? shading,
  }) {
    buf.write('<w:tc>');
    if (shading != null) {
      buf.write(
          '<w:tcPr><w:shd w:val="clear" w:color="auto" w:fill="$shading"/></w:tcPr>');
    }
    buf.write('<w:p><w:r>');
    if (bold) buf.write('<w:rPr><w:b/></w:rPr>');
    buf.write('<w:t xml:space="preserve">');
    buf.write(_escapeXml(text));
    buf.write('</w:t></w:r></w:p></w:tc>');
  }

  // ═══════════════════════════════════════════════════════════════════
  //  IMAGE PRE-LOADING
  // ═══════════════════════════════════════════════════════════════════

  /// Display dimensions in EMU (English Metric Units).
  /// 1 inch = 914400 EMU.  At 96 DPI, 1 pixel = 9525 EMU.
  static const _photoWidthEmu = 4500000; // ~4.92 inches
  static const _photoHeightEmu = 3375000; // ~3.69 inches (4:3)
  static const _sigWidthEmu = 1800000; // ~1.97 inches
  static const _sigHeightEmu = 750000; // ~0.82 inches

  /// Embeds an image upright (camera orientation applied) and sized to fit
  /// [boxEmu] without changing its shape (client file 3, 10 Nov 2026: photos
  /// were forced into a 4:3 landscape box). Falls back to the original bytes
  /// in the full box when they cannot be decoded.
  Future<_DocxImageRef> _imageRef(
    Uint8List bytes, {
    required String relId,
    required int imageIdx,
    required (int, int) maxPixels,
    required (int, int) boxEmu,
  }) async {
    final upright = await uprightImageWithin(
      bytes,
      maxWidth: maxPixels.$1,
      maxHeight: maxPixels.$2,
    );
    if (upright == null) {
      final ext = _detectImageFormat(bytes);
      return _DocxImageRef(
        relId: relId,
        mediaPath: 'media/image$imageIdx.$ext',
        bytes: bytes,
        extension: ext,
        contentType: ext == 'png' ? 'image/png' : 'image/jpeg',
        widthEmu: boxEmu.$1,
        heightEmu: boxEmu.$2,
      );
    }
    final size = upright.fitInto(boxEmu.$1.toDouble(), boxEmu.$2.toDouble());
    return _DocxImageRef(
      relId: relId,
      mediaPath: 'media/image$imageIdx.png',
      bytes: upright.bytes,
      extension: 'png',
      contentType: 'image/png',
      widthEmu: size.width.round(),
      heightEmu: size.height.round(),
    );
  }
  static const _maxDocxPhotos = 100;

  /// Pre-load signature and photo images from disk into byte arrays.
  ///
  /// Each image gets a unique relationship ID and is assigned a path
  /// inside the ZIP's `word/media/` folder.  The returned bundle is
  /// passed through the archive-building pipeline.
  Future<_DocxImageBundle> _preloadImages(ReportDocument doc) async {
    final allImages = <_DocxImageRef>[];
    final sigLookup = <String, _DocxImageRef>{};
    final photoImages = <_DocxImageRef>[];
    var imageIdx = 1;
    var relIdx = 2; // rId1 = styles; images start at rId2

    // Company logo for the first page
    _DocxImageRef? logo;
    final logoBytes = _config.reportCompanyLogo;
    if (logoBytes != null) {
      final ext = _detectImageFormat(logoBytes);
      final size = _logoSizeEmu(logoBytes);
      logo = _DocxImageRef(
        relId: 'rId$relIdx',
        mediaPath: 'media/image$imageIdx.$ext',
        bytes: logoBytes,
        extension: ext,
        contentType: ext == 'png' ? 'image/png' : 'image/jpeg',
        widthEmu: size.width,
        heightEmu: size.height,
      );
      allImages.add(logo);
      imageIdx++;
      relIdx++;
    }

    // Signature images
    if (_config.includeSignatures) {
      for (final sig in doc.signatures) {
        if (sig.filePath.isEmpty) continue;
        final file = File(sig.filePath);
        if (!await file.exists()) continue;
        try {
          final ref = await _imageRef(
            await file.readAsBytes(),
            relId: 'rId$relIdx',
            imageIdx: imageIdx,
            maxPixels: (900, 375),
            boxEmu: (_sigWidthEmu, _sigHeightEmu),
          );
          allImages.add(ref);
          sigLookup[sig.filePath] = ref;
          imageIdx++;
          relIdx++;
        } catch (e) {
          AppLogger.w('DocxGen', 'Failed to load signature image: $e');
        }
      }
    }

    // Photo images
    if (_config.includePhotos) {
      var paths = doc.photoFilePaths;
      if (paths.length > _maxDocxPhotos) {
        AppLogger.w('DocxGen',
            'Capping photos from ${paths.length} to $_maxDocxPhotos');
        paths = paths.sublist(0, _maxDocxPhotos);
      }
      for (final path in paths) {
        final file = File(path);
        if (!await file.exists()) continue;
        try {
          final ref = await _imageRef(
            await file.readAsBytes(),
            relId: 'rId$relIdx',
            imageIdx: imageIdx,
            maxPixels: (1600, 1600),
            boxEmu: (_photoWidthEmu, _photoHeightEmu),
          );
          allImages.add(ref);
          photoImages.add(ref);
          imageIdx++;
          relIdx++;
        } catch (e) {
          AppLogger.w('DocxGen', 'Failed to load photo: $e');
        }
      }
    }

    AppLogger.d(
        'DocxGen',
        'Pre-loaded ${allImages.length} images '
            '(${sigLookup.length} signatures, ${photoImages.length} photos)');

    return _DocxImageBundle(
      allImages: allImages,
      signatureLookup: sigLookup,
      photoImages: photoImages,
      logo: logo,
    );
  }

  /// The logo's display size: its own shape, inside the bar's logo column.
  static ({int width, int height}) _logoSizeEmu(Uint8List bytes) {
    final pixels = _imagePixelSize(bytes);
    if (pixels == null) {
      return (width: _logoMaxHeightEmu, height: _logoMaxHeightEmu);
    }
    final widthScale = _logoMaxWidthEmu / pixels.width;
    final heightScale = _logoMaxHeightEmu / pixels.height;
    final scale = widthScale < heightScale ? widthScale : heightScale;
    return (
      width: (pixels.width * scale).round(),
      height: (pixels.height * scale).round(),
    );
  }

  /// Pixel size read from a PNG or JPEG header; null when it cannot be read.
  static ({int width, int height})? _imagePixelSize(Uint8List b) {
    final data = ByteData.sublistView(b);
    if (_detectImageFormat(b) == 'png') {
      if (b.length < 24) return null;
      final width = data.getUint32(16);
      final height = data.getUint32(20);
      return width == 0 || height == 0 ? null : (width: width, height: height);
    }
    var i = 2;
    while (i + 9 < b.length) {
      if (b[i] != 0xFF) return null;
      final marker = b[i + 1];
      // SOF0-SOF15 carry the size; C4, C8 and CC are other tables.
      if (marker >= 0xC0 &&
          marker <= 0xCF &&
          marker != 0xC4 &&
          marker != 0xC8 &&
          marker != 0xCC) {
        final height = data.getUint16(i + 5);
        final width = data.getUint16(i + 7);
        return width == 0 || height == 0
            ? null
            : (width: width, height: height);
      }
      i += 2 + data.getUint16(i + 2);
    }
    return null;
  }

  /// Detect image format from magic bytes.
  ///
  /// Returns `'png'` for PNG files (magic: 89 50 4E 47), `'jpeg'` for
  /// everything else (JPEG is the most common format for photos).
  static String _detectImageFormat(Uint8List bytes) {
    if (bytes.length >= 4 &&
        bytes[0] == 0x89 &&
        bytes[1] == 0x50 &&
        bytes[2] == 0x4E &&
        bytes[3] == 0x47) {
      return 'png';
    }
    return 'jpeg';
  }

  // ═══════════════════════════════════════════════════════════════════
  //  HELPERS
  // ═══════════════════════════════════════════════════════════════════

  /// XML-escape text for safe embedding in OOXML.
  ///
  /// Delegates to [PdfSharedUtils.sanitize] first (strips HTML, decodes
  /// entities including numeric refs, normalises whitespace) then applies
  /// the five XML character escapes.
  String _escapeXml(String text) {
    return PdfSharedUtils.sanitize(text)
        .replaceAll('&', '&amp;')
        .replaceAll('<', '&lt;')
        .replaceAll('>', '&gt;')
        .replaceAll('"', '&quot;')
        .replaceAll("'", '&apos;');
  }

  String _pdfColorToHex(PdfColor color) {
    final r = (color.red * 255).round().toRadixString(16).padLeft(2, '0');
    final g = (color.green * 255).round().toRadixString(16).padLeft(2, '0');
    final b = (color.blue * 255).round().toRadixString(16).padLeft(2, '0');
    return '$r$g$b'.toUpperCase();
  }

  Future<String> _saveDocx(Uint8List bytes, String title) async {
    final dir = await getApplicationDocumentsDirectory();
    final reportsDir = Directory('${dir.path}/reports');
    if (!await reportsDir.exists()) {
      await reportsDir.create(recursive: true);
    }

    final sanitized = title
        .replaceAll(RegExp(r'[^\w\s-]'), '')
        .replaceAll(RegExp(r'\s+'), '_')
        .toLowerCase();
    final timestamp = DateTime.now().millisecondsSinceEpoch;
    final filename = '${sanitized}_v2_$timestamp.docx';

    final file = File('${reportsDir.path}/$filename');
    await file.writeAsBytes(bytes);
    return file.path;
  }

  void _reportProgress(String stage, double percent) {
    onProgress?.call(ExportProgress(
      stage: stage,
      percent: percent,
      message: stage,
    ));
  }
}

/// Reference to an image embedded in the DOCX ZIP archive.
class _DocxImageRef {
  const _DocxImageRef({
    required this.relId,
    required this.mediaPath,
    required this.bytes,
    required this.extension,
    required this.contentType,
    required this.widthEmu,
    required this.heightEmu,
  });

  /// Relationship ID (e.g. "rId2") used in DrawingML `r:embed` attributes.
  final String relId;

  /// Path inside the ZIP (e.g. "media/image1.png").
  final String mediaPath;

  final Uint8List bytes;

  /// File extension without dot: "png" or "jpeg".
  final String extension;

  /// MIME type: "image/png" or "image/jpeg".
  final String contentType;

  /// Display width in EMU (English Metric Units).
  final int widthEmu;

  /// Display height in EMU.
  final int heightEmu;
}

/// Bundle of pre-loaded images for the DOCX generator.
class _DocxImageBundle {
  const _DocxImageBundle({
    required this.allImages,
    required this.signatureLookup,
    required this.photoImages,
    this.logo,
  });

  /// Every image ref (signatures + photos), used for content types and rels.
  final List<_DocxImageRef> allImages;

  /// Signature image refs keyed by original file path.
  final Map<String, _DocxImageRef> signatureLookup;

  /// Photo image refs in display order.
  final List<_DocxImageRef> photoImages;

  /// The surveyor's company logo, when one is saved.
  final _DocxImageRef? logo;

  bool get hasImages => allImages.isNotEmpty;
  bool get hasPng => allImages.any((r) => r.extension == 'png');
  bool get hasJpeg => allImages.any((r) => r.extension == 'jpeg');
}

/// Isolate-safe representation of an archive file entry.
class _ArchiveEntry {
  const _ArchiveEntry(this.name, this.size, this.content);
  final String name;
  final int size;
  final Uint8List content;
}

/// Top-level function for compute() — ZIP-encodes archive entries off main thread.
List<int> _encodeZipIsolate(List<_ArchiveEntry> entries) {
  final archive = Archive();
  for (final entry in entries) {
    archive.addFile(ArchiveFile(entry.name, entry.size, entry.content));
  }
  return ZipEncoder().encode(archive);
}
