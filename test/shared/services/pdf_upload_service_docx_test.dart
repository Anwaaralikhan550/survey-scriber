// Client file of 11 Dec 2026: the server e-mail sent the PDF only; the Word report was never stored on the server.
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:survey_scriber/core/network/api_client.dart';
import 'package:survey_scriber/shared/services/pdf_upload_service.dart';

class _FakeApi implements ApiClient {
  final calls = <({String path, Object? data})>[];
  Map<String, dynamic>? sendReply;

  @override
  Future<Response<T>> post<T>(
    String path, {
    Object? data,
    Map<String, dynamic>? queryParameters,
    Options? options,
    CancelToken? cancelToken,
  }) async {
    calls.add((path: path, data: data));
    return Response<T>(requestOptions: RequestOptions(path: path), statusCode: 201, data: sendReply as T?);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  late Directory dir;
  late _FakeApi api;
  late PdfUploadService service;

  setUp(() {
    dir = Directory.systemTemp.createTempSync('upload_');
    api = _FakeApi();
    service = PdfUploadService(api);
  });
  tearDown(() => dir.deleteSync(recursive: true));

  test('the Word report goes to report-docx, the PDF to report-pdf', () async {
    final docx = File('${dir.path}/r.docx')..writeAsBytesSync([0x50, 0x4b, 3, 4]);
    final pdf = File('${dir.path}/r.pdf')..writeAsBytesSync([0x25, 0x50, 0x44, 0x46]);
    expect(await service.uploadReportDocx(surveyId: 's1', docxPath: docx.path), isTrue);
    expect(await service.uploadReportPdf(surveyId: 's1', pdfPath: pdf.path), isTrue);
    expect(api.calls.map((c) => c.path), ['surveys/s1/report-docx', 'surveys/s1/report-pdf']);
    final form = api.calls.first.data as FormData;
    expect(form.files.single.value.filename, 'report.docx');
    expect(form.files.single.value.contentType?.mimeType, 'application/vnd.openxmlformats-officedocument.wordprocessingml.document');
    expect((api.calls.last.data as FormData).files.single.value.filename, 'report.pdf');
  });

  test('a missing file is not an upload', () async {
    expect(await service.uploadReportDocx(surveyId: 's1', docxPath: '${dir.path}/none.docx'), isFalse);
    expect(api.calls, isEmpty);
  });

  test('the e-mail asks the server for the format on screen', () async {
    api.sendReply = {'message': 'Report sent to c@example.com'};
    await service.sendReportEmail(surveyId: 's1', recipientEmail: 'c@example.com', format: 'docx');
    expect((api.calls.single.data as Map)['format'], 'docx');
    expect(api.calls.single.path, 'surveys/s1/send-report');
  });
}
