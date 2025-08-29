import 'dart:convert';
import 'dart:io';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:mime/mime.dart';
import 'package:http_parser/http_parser.dart';

class ApiService {
  final String baseUrl;

  ApiService({required this.baseUrl});

  dynamic _processResponse(http.Response response) {
    final statusCode = response.statusCode;
    final body = response.body;

    if (statusCode >= 200 && statusCode < 300) {
      if (body.isNotEmpty) {
        return json.decode(body);
      } else {
        return null;
      }
    } else {
      throw ApiException('Error $statusCode: $body');
    }
  }

  Future<dynamic> login(String email, String password) async {
    final url = Uri.parse('$baseUrl/api/v1/auth/login');
    final response = await http.post(
      url,
      headers: {'Content-Type': 'application/json'},
      body: json.encode({'email': email, 'password': password}),
    );
    return _processResponse(response);
  }

  Future<dynamic> signup(String email, String password, String name) async {
    final url = Uri.parse('$baseUrl/api/v1/auth/register');
    final response = await http.post(
      url,
      headers: {'Content-Type': 'application/json'},
      body: json.encode({
        'email': email,
        'password': password,
        'full_name': name,
      }),
    );
    print('Registration Success: $response');
    return _processResponse(response);
  }

  Future<List<dynamic>> getFiles() async {
    final url = Uri.parse('$baseUrl/api/v1/files/list');
    final headers = await _buildAuthHeaders();
    final response = await http.get(url, headers: headers);
    final data = _processResponse(response);

    // Extract and return the list from the "files" key
    if (data is Map<String, dynamic> && data.containsKey('files')) {
      return List<dynamic>.from(data['files'] ?? []);
    } else {
      throw ApiException('Unexpected response format: no "files" list found');
    }
  }

  // Upload a file
  Future<Map<String, String>> _buildAuthHeaders() async {
    final token = await getToken();
    return {
      'Content-Type': 'application/json',
      if (token != null) 'Authorization': 'Bearer $token',
    };
  }

Future<dynamic> uploadFile(File file, {required String folderPath}) async {
  final url = Uri.parse('$baseUrl/api/v1/files/upload');
  final token = await getToken();

  final request = http.MultipartRequest('POST', url);

  if (token != null) {
    request.headers['Authorization'] = 'Bearer $token';
  }

  // Guess correct MIME type
  final mimeType = lookupMimeType(file.path) ?? 'application/octet-stream';
  final mimeParts = mimeType.split('/');

  request.files.add(
    http.MultipartFile(
      'file',
      file.readAsBytes().asStream(),
      file.lengthSync(),
      filename: file.path.split('/').last,
      contentType: MediaType(mimeParts[0], mimeParts[1]),
    ),
  );

  // Add required fields, folderPath is required
  request.fields['folder_path'] = folderPath;
  request.fields['access_level'] = 'private';

  final streamedResponse = await request.send();
  final response = await http.Response.fromStream(streamedResponse);
  return _processResponse(response);
}

  Future<http.Response> downloadFile(String fileId) async {
    final url = Uri.parse('$baseUrl/api/v1/files/$fileId/download');
    final headers = await _buildAuthHeaders();
    final response = await http.get(url, headers: headers);
    return response;
  }

  Future<dynamic> previewFile(String fileId) async {
    final url = Uri.parse('$baseUrl/api/v1/files/$fileId/preview');
    final headers = await _buildAuthHeaders();
    final response = await http.get(url, headers: headers);
    return _processResponse(response);
  }

  Future<dynamic> updateFile(
    String fileId,
    Map<String, dynamic> updatedData,
  ) async {
    final url = Uri.parse('$baseUrl/api/v1/files/$fileId');
    final headers = await _buildAuthHeaders();
    final response = await http.put(
      url,
      headers: headers,
      body: json.encode(updatedData),
    );
    return _processResponse(response);
  }

  Future<dynamic> deleteFile(String fileId) async {
    final url = Uri.parse('$baseUrl/api/v1/files/$fileId');
    final headers = await _buildAuthHeaders();
    final response = await http.delete(url, headers: headers);
    return _processResponse(response);
  }

  Future<List<dynamic>> getFolders() async {
    final url = Uri.parse('$baseUrl/api/v1/files/folders');
    final headers = await _buildAuthHeaders();
    final response = await http.get(url, headers: headers);
    final data = _processResponse(response);

    // Check if response data is a List directly
    if (data is List) {
      return List<dynamic>.from(data);
    }
    // If response data is a Map with folders list field, extract it
    else if (data is Map<String, dynamic> && data.containsKey('folders')) {
      return List<dynamic>.from(data['folders']);
    } else {
      throw ApiException('Unexpected response format: no folders list found');
    }
  }

  Future<dynamic> createFolder(String folderPath) async {
    final url = Uri.parse('$baseUrl/api/v1/files/folders');
    final headers = {
      'Content-Type': 'application/json',
      ...await _buildAuthHeaders(),
    };
    final body = json.encode({
      'folder_path': folderPath, // Only folder_path key needed
    });

    final response = await http.post(url, headers: headers, body: body);
    return _processResponse(response);
  }

  Future<Map<String, dynamic>> sendChatQuery(
    String query,
    String scope,
    String? contextId,
  ) async {
    final url = Uri.parse('$baseUrl/api/chat');
    final headers = await _buildAuthHeaders();
    final response = await http.post(
      url,
      headers: headers,
      body: json.encode({
        'contextScope': scope,
        'contextId': contextId,
        'query': query,
      }),
    );
    return Map<String, dynamic>.from(_processResponse(response));
  }

  Future<void> saveToken(String token) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('jwt_token', token);
  }

  Future<String?> getToken() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString('jwt_token');
  }

  Future<void> deleteToken() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('jwt_token');
  }

  Future<dynamic> deleteFolder(String folderId) async {
    final url = Uri.parse(
      '$baseUrl/api/v1/files/folders/$folderId?recursive=true',
    );
    final headers = await _buildAuthHeaders();
    final response = await http.delete(url, headers: headers);

    return _processResponse(response);
  }
}

class ApiException implements Exception {
  final String message;
  ApiException(this.message);

  @override
  String toString() => message;
}
