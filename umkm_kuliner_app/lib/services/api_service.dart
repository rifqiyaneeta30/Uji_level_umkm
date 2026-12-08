import 'dart:convert';
import 'dart:io';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

class ApiService {
  static const String _userIdKey = 'user_id';
  static const String _currentUserId = 'current';
  static const String _userRoleKey = 'user_role';
  static const String baseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'https://uji-level-umkm-26.vercel.app/',
  );
  static const Duration _requestTimeout = Duration(seconds: 15);

  static Uri _endpoint(String path) => Uri.parse(baseUrl).resolve(path);

  static Future<Map<String, dynamic>> register(
    String username,
    String email,
    String password,
    String role,
  ) async {
    final response = await http
        .post(
          _endpoint('register'),
          headers: {'Content-Type': 'application/json'},
          body: jsonEncode({
            'username': username,
            'email': email,
            'password': password,
            'role': role,
          }),
        )
        .timeout(_requestTimeout);

    return {
      'statusCode': response.statusCode,
      'body': jsonDecode(response.body),
    };
  }

  static Future<Map<String, dynamic>> login(
    String email,
    String password,
    String role,
  ) async {
    final response = await http
        .post(
          _endpoint('login'),
          headers: {'Content-Type': 'application/json'},
          body: jsonEncode({
            'email': email,
            'password': password,
            'role': role,
          }),
        )
        .timeout(_requestTimeout);

    if (response.statusCode == 200) {
      final data = jsonDecode(response.body);
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('token', data['token']);
      await prefs.setString('username', data['user']['username']);
      await prefs.setString('email', data['user']['email']);
      await prefs.setString(_userIdKey, data['user']['id'].toString());
      await prefs.setString(_userRoleKey, data['user']['role'].toString());
    }

    return {
      'statusCode': response.statusCode,
      'body': jsonDecode(response.body),
    };
  }

  static Future<List<dynamic>> getCategories() async {
    final response = await http.get(_endpoint('categories'));
    if (response.statusCode == 200) {
      final data = jsonDecode(response.body);
      return data['data'];
    } else {
      throw Exception('Gagal memuat kategori');
    }
  }

  static Future<List<dynamic>> getMenus() async {
    final response = await http
        .get(_endpoint('menus'))
        .timeout(_requestTimeout);
    if (response.statusCode == 200) {
      final data = jsonDecode(response.body);
      return data['data'];
    } else {
      throw Exception('Gagal memuat menu');
    }
  }

  static Future<String?> getCurrentRole() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_userRoleKey);
  }

  static Future<Map<String, String>> getSavedUserDetails() async {
    final prefs = await SharedPreferences.getInstance();
    return {
      'username': prefs.getString('username') ?? '',
      'email': prefs.getString('email') ?? '',
      'role': prefs.getString(_userRoleKey) ?? 'customer',
    };
  }

  static Future<Map<String, dynamic>> getCurrentUserProfile() async {
    final prefs = await SharedPreferences.getInstance();
    final token = prefs.getString('token');
    if (token == null || token.isEmpty) {
      throw Exception('Sesi login tidak ditemukan.');
    }

    final response = await http
        .get(_endpoint('profile'), headers: {'Authorization': 'Bearer $token'})
        .timeout(_requestTimeout);
    final body = jsonDecode(response.body) as Map<String, dynamic>;
    if (response.statusCode != 200 || body['user'] is! Map) {
      throw Exception(body['message'] ?? 'Gagal memuat profil akun.');
    }

    final user = Map<String, dynamic>.from(body['user'] as Map);
    if (user['username'] != null) {
      await prefs.setString('username', user['username'].toString());
    }
    if (user['email'] != null) {
      await prefs.setString('email', user['email'].toString());
    }
    if (user['role'] != null) {
      await prefs.setString(_userRoleKey, user['role'].toString());
    }
    return user;
  }

  static Future<void> logout() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('token');
    await prefs.remove('username');
    await prefs.remove('email');
    await prefs.remove(_userIdKey);
    await prefs.remove(_userRoleKey);
  }

  static Future<Map<String, dynamic>> createMenu({
    required String name,
    required String description,
    required int price,
    required int categoryId,
    File? imageFile,
  }) {
    return _saveMenu(
      'POST',
      'menus',
      name: name,
      description: description,
      price: price,
      categoryId: categoryId,
      imageFile: imageFile,
    );
  }

  static Future<Map<String, dynamic>> updateMenu({
    required int id,
    required String name,
    required String description,
    required int price,
    required int categoryId,
    File? imageFile,
  }) {
    return _saveMenu(
      'PUT',
      'menus/$id',
      name: name,
      description: description,
      price: price,
      categoryId: categoryId,
      imageFile: imageFile,
    );
  }

  static Future<Map<String, dynamic>> _saveMenu(
    String method,
    String path, {
    required String name,
    required String description,
    required int price,
    required int categoryId,
    File? imageFile,
  }) async {
    final prefs = await SharedPreferences.getInstance();
    final token = prefs.getString('token');
    final request = http.MultipartRequest(method, _endpoint(path))
      ..headers['Authorization'] = 'Bearer $token'
      ..fields.addAll({
        'name': name,
        'description': description,
        'price': price.toString(),
        'category_id': categoryId.toString(),
      });

    if (imageFile != null) {
      request.files.add(
        await http.MultipartFile.fromPath('photo', imageFile.path),
      );
    }

    final streamedResponse = await request.send().timeout(_requestTimeout);
    final response = await http.Response.fromStream(streamedResponse);
    return {
      'statusCode': response.statusCode,
      'body': jsonDecode(response.body),
    };
  }

  static Future<Map<String, dynamic>> deleteMenu(int id) async {
    final prefs = await SharedPreferences.getInstance();
    final token = prefs.getString('token');
    final response = await http
        .delete(
          _endpoint('menus/$id'),
          headers: {'Authorization': 'Bearer $token'},
        )
        .timeout(_requestTimeout);
    return {
      'statusCode': response.statusCode,
      'body': jsonDecode(response.body),
    };
  }

  static Future<Map<String, dynamic>> uploadProfilePhoto(File imageFile) async {
    final prefs = await SharedPreferences.getInstance();
    final token = prefs.getString('token');

    var request = http.MultipartRequest(
      'POST',
      _endpoint('profile/upload-photo'),
    );
    request.headers['Authorization'] = 'Bearer $token';
    request.files.add(
      await http.MultipartFile.fromPath('photo', imageFile.path),
    );

    var streamedResponse = await request.send();
    var response = await http.Response.fromStream(streamedResponse);
    final body = jsonDecode(response.body);

    if (response.statusCode == 200 && body['profile_picture_url'] is String) {
      final userId = prefs.getString(_userIdKey) ?? _currentUserId;
      await prefs.setString(
        'profile_picture_$userId',
        body['profile_picture_url'] as String,
      );
    }

    return {'statusCode': response.statusCode, 'body': body};
  }

  static Future<String?> getProfilePictureUrl() async {
    final prefs = await SharedPreferences.getInstance();
    final userId = prefs.getString(_userIdKey) ?? _currentUserId;
    return prefs.getString('profile_picture_$userId');
  }
}
