import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:vessel_assist/features/assistant/assistant_api.dart';

void main() {
  const id = 'aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa';
  final endpoint = Uri.parse('https://script.google.com/macros/s/test/exec');
  const messages = [
    {'role': 'user', 'content': 'Translate this email.'},
  ];

  test('Assistant follows Google receipt redirect with GET', () async {
    final methods = <String>[];
    final api = AssistantApi(
      client: MockClient((request) async {
        methods.add(request.method);
        if (request.method == 'POST') {
          final body = jsonDecode(request.body);
          expect(body['id'], id);
          expect(body['messages'], messages);
          expect(body.containsKey('api_key'), isFalse);
          return http.Response(
            '',
            302,
            headers: {
              'location': 'https://script.googleusercontent.com/macros/echo',
            },
          );
        }
        return http.Response(
          jsonEncode({'ok': true, 'id': id, 'answer': 'Draft email'}),
          200,
        );
      }),
    );
    expect(
      await api.send(
        endpoint: endpoint,
        accessCode: 'pilot',
        requestId: id,
        messages: messages,
        mode: 'email',
      ),
      'Draft email',
    );
    expect(methods, ['POST', 'GET']);
  });

  test('Assistant rejects mismatched request IDs', () async {
    final api = AssistantApi(
      client: MockClient(
        (_) async => http.Response(
          jsonEncode({'ok': true, 'id': 'other', 'answer': 'Wrong chat'}),
          200,
        ),
      ),
    );
    await expectLater(
      api.send(
        endpoint: endpoint,
        accessCode: 'pilot',
        requestId: id,
        messages: messages,
        mode: 'email',
      ),
      throwsFormatException,
    );
  });

  test('Assistant reports invalid access and quota errors without accepting an answer', () async {
    for (final error in ['unauthorized', 'limit', 'busy', 'not_configured']) {
      final api = AssistantApi(
        client: MockClient(
          (_) async =>
              http.Response(jsonEncode({'ok': false, 'error': error}), 200),
        ),
      );
      await expectLater(
        api.send(
          endpoint: endpoint,
          accessCode: 'pilot',
          requestId: id,
          messages: messages,
          mode: 'email',
        ),
        throwsFormatException,
      );
    }
  });
}
