import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

class AssistantApi {
  AssistantApi({this.client});
  final http.Client? client;

  Future<String> send({
    required Uri endpoint,
    required String accessCode,
    required String requestId,
    required List<Map<String, String>> messages,
    required String mode,
  }) async {
    final transport = client ?? http.Client();
    try {
      var response = await transport
          .post(
            endpoint,
            headers: {'Content-Type': 'text/plain; charset=utf-8'},
            body: jsonEncode({
              'id': requestId,
              'access_code': accessCode,
              'mode': mode,
              'messages': messages,
            }),
          )
          .timeout(const Duration(seconds: 90));
      if (response.statusCode == 302 || response.statusCode == 303) {
        final location = response.headers['location'];
        if (location == null) {
          throw const FormatException('Missing server response.');
        }
        final url = endpoint.resolve(location);
        if (url.scheme != 'https' ||
            url.host != 'script.googleusercontent.com') {
          throw const FormatException('Unexpected server redirect.');
        }
        response = await transport
            .get(url)
            .timeout(const Duration(seconds: 90));
      }
      if (response.statusCode != 200) {
        throw const FormatException(
          'Assistant server is unavailable. Try again.',
        );
      }
      final body = jsonDecode(response.body);
      if (body is! Map) {
        throw const FormatException('Invalid assistant response.');
      }
      if (body['ok'] != true) {
        const errors = {
          'unauthorized':
              'Assistant access is unavailable. Please try again later.',
          'not_configured': 'The assistant server has not been configured.',
          'limit':
              'The daily assistant limit has been reached. Try again tomorrow.',
          'quota': 'The free AI quota is currently exhausted. Please try again later.',
          'busy': 'The assistant is processing this request. Retry shortly.',
          'invalid': 'This conversation is too long. Start a new chat.',
          'upstream': 'The AI service could not respond. Please retry.',
        };
        throw FormatException(
          errors[body['error']] ?? 'Could not get a response.',
        );
      }
      final answer = body['answer'];
      if (body['id'] != requestId ||
          answer is! String ||
          answer.trim().isEmpty) {
        throw const FormatException('Invalid assistant response.');
      }
      return answer;
    } on TimeoutException {
      throw const FormatException(
        'Response timed out. Retry to check the same request.',
      );
    } on FormatException {
      rethrow;
    } catch (_) {
      throw const FormatException(
        'Could not connect. Check your internet connection.',
      );
    } finally {
      if (client == null) transport.close();
    }
  }
}
