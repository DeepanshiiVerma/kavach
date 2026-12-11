import 'dart:convert';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:http/http.dart' as http;

const baseUrl = String.fromEnvironment('API_URL', defaultValue: 'http://127.0.0.1:8080');
const firebaseEnabled = bool.fromEnvironment('FIREBASE_ENABLED', defaultValue: false);

class KavachApi {
  Future<dynamic> request(String path, {String method = 'POST', Object? body}) async {
    final headers = <String, String>{'Content-Type': 'application/json'};
    if (firebaseEnabled) {
      final token = await FirebaseAuth.instance.currentUser?.getIdToken();
      if (token == null) throw Exception('Sign in first');
      headers['Authorization'] = 'Bearer $token';
    }
    final request = http.Request(method, Uri.parse('$baseUrl$path'));
    request.headers.addAll(headers);
    if (body != null) request.body = jsonEncode(body);
    final response = await http.Response.fromStream(await request.send())
        .timeout(const Duration(seconds: 40));
    final data = jsonDecode(response.body);
    if (response.statusCode >= 400) {
      throw Exception(data is Map ? data['error'] : 'Request failed');
    }
    return data;
  }
}
