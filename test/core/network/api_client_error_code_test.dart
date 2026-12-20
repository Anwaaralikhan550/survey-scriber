// Client 15 Dec 2026 (booking override): the app must see which 400 the server means as "ask the user first".
import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:survey_scriber/core/error/exceptions.dart';
import 'package:survey_scriber/core/network/api_client.dart';

class _Answer implements HttpClientAdapter {
  _Answer(this.status, this.body);

  final int status;
  final Map<String, dynamic> body;

  @override
  Future<ResponseBody> fetch(RequestOptions options, Stream<Uint8List>? requestStream, Future<void>? cancelFuture) async =>
      ResponseBody.fromString(jsonEncode(body), status, headers: {
        Headers.contentTypeHeader: ['application/json'],
      });

  @override
  void close({bool force = false}) {}
}

Future<Object> _refused(int status, Map<String, dynamic> body) async {
  final dio = Dio(BaseOptions(baseUrl: 'http://localhost'))..httpClientAdapter = _Answer(status, body);
  try {
    await ApiClient(dio).post<Map<String, dynamic>>('scheduling/bookings', data: {});
  } catch (e) {
    return e;
  }
  fail('the request was not refused');
}

void main() {
  test('a 400 carries the error name of the server and its message', () async {
    final e = await _refused(400, {
      'success': false,
      'statusCode': 400,
      'message': 'Booking must be within working hours (09:00 - 17:00)',
      'error': 'BOOKING_OVERRIDABLE',
      'details': {'reasons': ['WORKING_HOURS']},
    });
    expect(e, isA<ValidationException>());
    expect((e as ValidationException).code, 'BOOKING_OVERRIDABLE');
    expect(e.message, 'Booking must be within working hours (09:00 - 17:00)');
  });

  test('another 400 keeps its own error name and message', () async {
    final e = await _refused(400, {'success': false, 'statusCode': 400, 'message': 'End time must be after start time', 'error': 'BadRequestException'});
    expect((e as ValidationException).code, 'BadRequestException');
    expect(e.message, 'End time must be after start time');
  });
}
