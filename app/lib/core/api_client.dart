import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';

import '../db/local_store.dart';
import 'constants.dart';

/// 接口异常，便于页面统一提示
class ApiException implements Exception {
  final int code;
  final String message;
  ApiException(this.code, this.message);

  @override
  String toString() => message;
}

/// 统一网络层：自动带 token、统一解包 Result、401 时清理登录态
class Api {
  static late Dio _dio;

  static void init() {
    _dio = Dio(BaseOptions(
      baseUrl: ApiConfig.baseUrl,
      connectTimeout: const Duration(seconds: 10),
      receiveTimeout: const Duration(seconds: 20),
      headers: {'Content-Type': 'application/json'},
    ));

    _dio.interceptors.add(InterceptorsWrapper(
      onRequest: (options, handler) {
        // 每次请求都实时取 baseUrl，支持运行期切换服务器
        options.baseUrl = ApiConfig.baseUrl;
        final token = LocalStore.token;
        if (token != null && token.isNotEmpty) {
          options.headers['Authorization'] = 'Bearer $token';
        }
        handler.next(options);
      },
    ));

    if (kDebugMode) {
      _dio.interceptors.add(LogInterceptor(requestBody: false, responseBody: false));
    }
  }

  static Future<dynamic> get(String path, {Map<String, dynamic>? query}) async {
    try {
      final res = await _dio.get(path, queryParameters: query);
      return _unwrap(res);
    } on DioException catch (e) {
      throw _toException(e);
    }
  }

  static Future<dynamic> post(String path, {Object? data, Map<String, dynamic>? query}) async {
    try {
      final res = await _dio.post(path, data: data, queryParameters: query);
      return _unwrap(res);
    } on DioException catch (e) {
      throw _toException(e);
    }
  }

  static Future<dynamic> put(String path, {Object? data, Map<String, dynamic>? query}) async {
    try {
      final res = await _dio.put(path, data: data, queryParameters: query);
      return _unwrap(res);
    } on DioException catch (e) {
      throw _toException(e);
    }
  }

  static Future<dynamic> delete(String path, {Object? data}) async {
    try {
      final res = await _dio.delete(path, data: data);
      return _unwrap(res);
    } on DioException catch (e) {
      throw _toException(e);
    }
  }

  /// 上传文件（导入单词文件）
  static Future<dynamic> upload(String path, String filePath, {String field = 'file', Map<String, dynamic>? extra}) async {
    try {
      final form = FormData.fromMap({
        field: await MultipartFile.fromFile(filePath),
        ...?extra,
      });
      final res = await _dio.post(path, data: form);
      return _unwrap(res);
    } on DioException catch (e) {
      throw _toException(e);
    }
  }

  /// 上传内存中的文件字节（Android 上部分文件没有真实路径）
  static Future<dynamic> uploadBytes(String path, String filename, List<int> bytes,
      {String field = 'file', Map<String, dynamic>? extra}) async {
    try {
      final form = FormData.fromMap({
        field: MultipartFile.fromBytes(bytes, filename: filename),
        ...?extra,
      });
      final res = await _dio.post(path, data: form);
      return _unwrap(res);
    } on DioException catch (e) {
      throw _toException(e);
    }
  }

  static dynamic _unwrap(Response res) {
    final body = res.data;
    if (body is Map && body['code'] != null) {
      final code = body['code'] as int;
      if (code == 200) return body['data'];
      if (code == 401) {
        LocalStore.clearLogin();
      }
      throw ApiException(code, (body['msg'] ?? '请求失败').toString());
    }
    return body;
  }

  static ApiException _toException(DioException e) {
    final status = e.response?.statusCode;
    if (status == 401) {
      LocalStore.clearLogin();
      return ApiException(401, '登录已过期，请重新登录');
    }
    switch (e.type) {
      case DioExceptionType.connectionTimeout:
      case DioExceptionType.receiveTimeout:
        return ApiException(-1, '网络超时，请检查网络后重试');
      case DioExceptionType.connectionError:
        return ApiException(-2, '无法连接服务器，已切换离线模式');
      default:
        return ApiException(-3, e.message ?? '网络异常');
    }
  }
}
