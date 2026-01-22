import 'dart:convert';
import 'dart:io';
import 'package:dio/dio.dart';
import 'package:property_tax_app/models/payment.dart';
import 'package:property_tax_app/models/taxpayer.dart';
import 'package:property_tax_app/models/user.dart';
import 'package:property_tax_app/utils/logger.dart';
import 'package:shared_preferences/shared_preferences.dart';

class ApiService {
  static const String _baseUrl = 'https://api.propertytax.app';
  static const String _apiVersion = '/v1';
  
  final Dio _dio = Dio(
    BaseOptions(
      baseUrl: _baseUrl + _apiVersion,
      connectTimeout: const Duration(seconds: 30),
      receiveTimeout: const Duration(seconds: 30),
      responseType: ResponseType.json,
    ),
  );

  static final ApiService _instance = ApiService._internal();
  factory ApiService() => _instance;
  
  ApiService._internal() {
    _setupInterceptors();
  }

  void _setupInterceptors() {
    _dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) async {
          // Add auth token if available
          final prefs = await SharedPreferences.getInstance();
          final token = prefs.getString('auth_token');
          
          if (token != null) {
            options.headers['Authorization'] = 'Bearer $token';
          }
          
          options.headers['Content-Type'] = 'application/json';
          options.headers['Accept'] = 'application/json';
          
          logger.network(
            options.method,
            '${options.baseUrl}${options.path}',
            headers: options.headers,
            body: options.data,
          );
          
          return handler.next(options);
        },
        onResponse: (response, handler) {
          logger.network(
            response.requestOptions.method,
            '${response.requestOptions.baseUrl}${response.requestOptions.path}',
            statusCode: response.statusCode,
            response: response.data,
          );
          return handler.next(response);
        },
        onError: (DioException error, handler) async {
          logger.e(
            'API Error',
            error,
            error.stackTrace,
            context: '${error.requestOptions.method} ${error.requestOptions.path}',
          );
          
          // Handle 401 Unauthorized
          if (error.response?.statusCode == 401) {
            // TODO: Implement token refresh logic
            // await _refreshToken();
            // return _retry(error.requestOptions);
          }
          
          return handler.next(error);
        },
      ),
    );
  }

  // Auth Endpoints
  Future<User> login(String email, String password) async {
    try {
      final response = await _dio.post(
        '/auth/login',
        data: {'email': email, 'password': password},
      );
      
      final user = User.fromJson(response.data['user']);
      final token = response.data['token'] as String;
      
      // Save token
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('auth_token', token);
      
      return user;
    } on DioException catch (e) {
      _handleApiError(e);
    } catch (e) {
      logger.e('Login error', e);
      rethrow;
    }
  }

  Future<void> logout() async {
    try {
      await _dio.post('/auth/logout');
    } finally {
      // Clear auth data regardless of API call success
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove('auth_token');
    }
  }

  // Taxpayer Endpoints
  Future<List<Taxpayer>> getTaxpayers({DateTime? updatedAfter}) async {
    try {
      final params = {
        if (updatedAfter != null) 'updated_after': updatedAfter.toIso8601String(),
      };
      
      final response = await _dio.get(
        '/taxpayers',
        queryParameters: params,
      );
      
      return (response.data as List)
          .map((item) => Taxpayer.fromJson(item))
          .toList();
    } on DioException catch (e) {
      _handleApiError(e);
    } catch (e) {
      logger.e('Get taxpayers error', e);
      rethrow;
    }
  }

  Future<Taxpayer> saveTaxpayer(Taxpayer taxpayer) async {
    try {
      final response = await (taxpayer.id.isEmpty
          ? _dio.post('/taxpayers', data: taxpayer.toJson())
          : _dio.put('/taxpayers/${taxpayer.id}', data: taxpayer.toJson()));
      
      return Taxpayer.fromJson(response.data);
    } on DioException catch (e) {
      _handleApiError(e);
    } catch (e) {
      logger.e('Save taxpayer error', e);
      rethrow;
    }
  }

  // Payment Endpoints
  Future<List<Payment>> getPayments({DateTime? updatedAfter}) async {
    try {
      final params = {
        if (updatedAfter != null) 'updated_after': updatedAfter.toIso8601String(),
      };
      
      final response = await _dio.get(
        '/payments',
        queryParameters: params,
      );
      
      return (response.data as List)
          .map((item) => Payment.fromJson(item))
          .toList();
    } on DioException catch (e) {
      _handleApiError(e);
    } catch (e) {
      logger.e('Get payments error', e);
      rethrow;
    }
  }

  Future<Payment> savePayment(Payment payment) async {
    try {
      final response = await (payment.id.isEmpty
          ? _dio.post('/payments', data: payment.toJson())
          : _dio.put('/payments/${payment.id}', data: payment.toJson()));
      
      return Payment.fromJson(response.data);
    } on DioException catch (e) {
      _handleApiError(e);
    } catch (e) {
      logger.e('Save payment error', e);
      rethrow;
    }
  }

  // Receipt Endpoints
  Future<String> uploadReceipt({
    required String paymentId,
    required List<int> pdfBytes,
  }) async {
    try {
      final formData = FormData.fromMap({
        'receipt': MultipartFile.fromBytes(pdfBytes, filename: 'receipt_$paymentId.pdf'),
      });
      
      final response = await _dio.post(
        '/payments/$paymentId/receipt',
        data: formData,
      );
      
      return response.data['url'] as String;
    } on DioException catch (e) {
      _handleApiError(e);
    } catch (e) {
      logger.e('Upload receipt error', e);
      rethrow;
    }
  }

  Future<Payment> updatePaymentReceipt(String paymentId, String receiptUrl) async {
    try {
      final response = await _dio.patch(
        '/payments/$paymentId',
        data: {'receiptUrl': receiptUrl},
      );
      
      return Payment.fromJson(response.data);
    } on DioException catch (e) {
      _handleApiError(e);
    } catch (e) {
      logger.e('Update payment receipt error', e);
      rethrow;
    }
  }

  // Report Endpoints
  Future<List<Map<String, dynamic>>> generateReport({
    required String reportType,
    DateTime? startDate,
    DateTime? endDate,
    String? districtId,
    String? collectorId,
  }) async {
    try {
      final params = {
        'report_type': reportType,
        if (startDate != null) 'start_date': startDate.toIso8601String(),
        if (endDate != null) 'end_date': endDate.toIso8601String(),
        if (districtId != null) 'district_id': districtId,
        if (collectorId != null) 'collector_id': collectorId,
      };
      
      final response = await _dio.get(
        '/reports',
        queryParameters: params,
      );
      
      return List<Map<String, dynamic>>.from(response.data);
    } on DioException catch (e) {
      _handleApiError(e);
    } catch (e) {
      logger.e('Generate report error', e);
      rethrow;
    }
  }

  // Search Endpoint
  Future<List<dynamic>> search({
    required String query,
    List<String>? filters,
    int page = 1,
    int limit = 20,
  }) async {
    try {
      final response = await _dio.get(
        '/search',
        queryParameters: {
          'q': query,
          if (filters != null) 'filters': filters.join(','),
          'page': page,
          'limit': limit,
        },
      );
      
      return response.data['results'] as List;
    } on DioException catch (e) {
      _handleApiError(e);
    } catch (e) {
      logger.e('Search error', e);
      rethrow;
    }
  }

  // Error Handling
  void _handleApiError(DioException e) {
    logger.e(
      'API Error: ${e.message}',
      e,
      e.stackTrace,
      context: '${e.requestOptions.method} ${e.requestOptions.path}',
    );
    
    String message = 'An error occurred';
    
    if (e.response != null) {
      final data = e.response?.data;
      if (data is Map && data['message'] != null) {
        message = data['message'];
      } else if (e.response?.statusMessage != null) {
        message = e.response!.statusMessage!;
      }
    } else if (e.type == DioExceptionType.connectionTimeout) {
      message = 'Connection timeout. Please check your internet connection.';
    } else if (e.type == DioExceptionType.receiveTimeout) {
      message = 'Server took too long to respond. Please try again.';
    } else if (e.type == DioExceptionType.connectionError) {
      message = 'Unable to connect to the server. Please check your internet connection.';
    }
    
    throw ApiException(
      message: message,
      statusCode: e.response?.statusCode,
      data: e.response?.data,
    );
  }
  
  // Retry failed requests with new token
  Future<Response<dynamic>> _retry(RequestOptions requestOptions) async {
    final options = Options(
      method: requestOptions.method,
      headers: requestOptions.headers,
    );
    
    return _dio.request<dynamic>(
      requestOptions.path,
      data: requestOptions.data,
      queryParameters: requestOptions.queryParameters,
      options: options,
    );
  }
  
  // Refresh auth token
  Future<void> _refreshToken() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final refreshToken = prefs.getString('refresh_token');
      
      if (refreshToken == null) {
        throw const ApiException(message: 'No refresh token available');
      }
      
      final response = await _dio.post(
        '/auth/refresh',
        data: {'refresh_token': refreshToken},
      );
      
      final newToken = response.data['token'] as String;
      await prefs.setString('auth_token', newToken);
    } catch (e) {
      // If refresh fails, clear auth data and navigate to login
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove('auth_token');
      await prefs.remove('refresh_token');
      
      // TODO: Navigate to login screen
      // Get.offAllNamed(Routes.login);
      
      rethrow;
    }
  }
}

class ApiException implements Exception {
  final String message;
  final int? statusCode;
  final dynamic data;
  
  const ApiException({
    required this.message,
    this.statusCode,
    this.data,
  });
  
  @override
  String toString() => 'ApiException: $message';
}
