// ignore_for_file: avoid_print

import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart' show kIsWeb;

import '../models/daily_defect.dart';
import 'lacquer_documents_service.dart' show errorMessage;

class ApiService {
  static final ApiService _instance = ApiService._internal();
  factory ApiService() => _instance;
  ApiService._internal() {
    _initInterceptors(); // Initialize interceptors only once
  }

  final Dio _dio = Dio(
    BaseOptions(
      baseUrl: 'https://pdf-search-backend-tlcvietnam-282948b11d32.herokuapp.com/',  // Production backend
      connectTimeout: const Duration(seconds: 120),
      receiveTimeout: const Duration(seconds: 120),
      headers: {'Content-Type': 'application/json'},
    ),
  );

  // Interceptor tùy chọn: Log request/response cho debug
  void _initInterceptors() {
    _dio.interceptors.add(
      LogInterceptor(
        requestBody: true,
        responseBody: false,  // Don't log large response bodies
        requestHeader: false,
        logPrint: (obj) {
          // Only log important info, skip large responses
          if (obj.toString().length < 1000) {
            print(obj);
          } else {
            print('${obj.toString().substring(0, 200)}... [truncated ${obj.toString().length} chars]');
          }
        },
      ),
    );
  }

  // Gọi search API (sau thay baseUrl thành server thật)
  Future<List<dynamic>> searchPdfs(String query) async {
    try {
      final response = await _dio.get('search', queryParameters: {'query': query});  // Lấy 5 posts mock
      if (response.statusCode == 200) {
        return response.data;  // Trả list JSON
      } else {
        throw Exception('Server error: ${response.statusCode}');
      }
    } on DioException catch (e) {
      throw Exception('Network error: ${e.message}');
    }
  }

  // Fetch colors data from /colors endpoint (all databases)
  Future<Map<String, List<dynamic>>> fetchColors() async {
    try {
      final response = await _dio.get('colors');
      if (response.statusCode == 200) {
        return Map<String, List<dynamic>>.from(response.data);
      } else {
        throw Exception('Server error: ${response.statusCode}');
      }
    } on DioException catch (e) {
      throw Exception('Network error: ${e.message}');
    }
  }

  // Fetch specific color database
  Future<List<dynamic>> fetchColorTable(String tableName) async {
    try {
      final response = await _dio.get('colors/$tableName');

      if (response.statusCode == 200) {
        if (response.data is List) {
          return List<dynamic>.from(response.data);
        } else if (response.data is Map) {
          // If backend returns {data: [...]} format
          if (response.data['data'] != null && response.data['data'] is List) {
            return List<dynamic>.from(response.data['data']);
          }
          // If backend returns the data directly in a map with table name
          if (response.data[tableName] != null && response.data[tableName] is List) {
            return List<dynamic>.from(response.data[tableName]);
          }
        }
        throw Exception('Unexpected response format: ${response.data.runtimeType}');
      } else {
        throw Exception('Server error: ${response.statusCode}');
      }
    } on DioException catch (e) {
      throw Exception('Network error: ${e.message}');
    } catch (e) {
      throw Exception('Error: $e');
    }
  }

  // ASANA task per on-going custom color row, keyed by row id
  Future<Map<String, dynamic>> fetchCustomColorAsanaTasks() async {
    try {
      final response = await _dio.get('colors/custom_color/asana-tasks');
      return Map<String, dynamic>.from(response.data['tasks'] as Map);
    } on DioException catch (e) {
      throw Exception('Network error: ${e.message}');
    }
  }

  // Search across all color databases
  Future<List<dynamic>> searchColors(String query) async {
    try {
      final response = await _dio.get('colors/search', queryParameters: {'query': query});

      if (response.statusCode == 200) {
        if (response.data is List) {
          return List<dynamic>.from(response.data);
        } else if (response.data is Map) {
          // If backend returns {results: [...]} format
          if (response.data['results'] != null && response.data['results'] is List) {
            return List<dynamic>.from(response.data['results']);
          }
          // If backend returns {table1: [...], table2: [...]} format
          // Combine all results into one list
          List<dynamic> allResults = [];
          response.data.forEach((key, value) {
            if (value is List) {
              allResults.addAll(value);
            }
          });
          return allResults;
        }
        throw Exception('Unexpected search response format: ${response.data.runtimeType}');
      } else {
        throw Exception('Server error: ${response.statusCode}');
      }
    } on DioException catch (e) {
      print('Search DioException: ${e.type}');
      print('Search error message: ${e.message}');
      throw Exception('Network error: ${e.message}');
    } catch (e) {
      print('Search general error: $e');
      throw Exception('Error: $e');
    }
  }

  // Fetch all dims data from /dims endpoint (both standard and custom in one call)
  Future<Map<String, List<dynamic>>> fetchAllDims({int retries = 2}) async {
    int attempt = 0;
    
    while (attempt <= retries) {
      try {
        attempt++;
        print('🔄 Fetching all dims... (attempt $attempt/${retries + 1})');
        
        // Use extended timeout for this large data request
        final response = await _dio.get(
          'dims',
          options: Options(
            receiveTimeout: const Duration(minutes: 5),
            sendTimeout: const Duration(minutes: 5),
            validateStatus: (status) => status! < 500, // Accept any status < 500
          ),
        );
        
        print('✓ Dims response received: ${response.statusCode}');
        
        if (response.statusCode == 200) {
          if (response.data is Map) {
            Map<String, List<dynamic>> result = {};
            
            // Extract standard_dims
            if (response.data['standard_dims'] is List) {
              result['standard_dims'] = List<dynamic>.from(response.data['standard_dims']);
              print('✓ Extracted ${result['standard_dims']!.length} standard dims');
            } else {
              print('⚠ standard_dims not found or not a list');
              result['standard_dims'] = [];
            }
            
            // Extract custom_dims
            if (response.data['custom_dims'] is List) {
              result['custom_dims'] = List<dynamic>.from(response.data['custom_dims']);
              print('✓ Extracted ${result['custom_dims']!.length} custom dims');
            } else {
              print('⚠ custom_dims not found or not a list');
              result['custom_dims'] = [];
            }
            
            return result;
          }
          throw Exception('Unexpected response format: ${response.data.runtimeType}');
        } else {
          throw Exception('Server error: ${response.statusCode}');
        }
      } on DioException catch (e) {
        print('❌ Dims DioException (attempt $attempt): ${e.type}');
        print('❌ Error message: ${e.message}');
        
        // If this is the last attempt, throw the error
        if (attempt > retries) {
          if (e.type == DioExceptionType.connectionTimeout) {
            throw Exception('Connection timeout after $attempt attempts. Please check your internet connection.');
          } else if (e.type == DioExceptionType.receiveTimeout) {
            throw Exception('Server timeout after $attempt attempts. Please try again later.');
          } else if (e.type == DioExceptionType.sendTimeout) {
            throw Exception('Request timeout after $attempt attempts. Please try again.');
          } else if (e.type == DioExceptionType.connectionError) {
            throw Exception('Connection error. Please check your internet connection.');
          } else {
            throw Exception('Network error: ${e.message}');
          }
        }
        
        // Wait before retrying
        print('⏳ Waiting 2 seconds before retry...');
        await Future.delayed(const Duration(seconds: 2));
      } catch (e) {
        print('❌ Dims general error (attempt $attempt): $e');
        
        if (attempt > retries) {
          throw Exception('Error: $e');
        }
        
        await Future.delayed(const Duration(seconds: 2));
      }
    }
    
    throw Exception('Failed to fetch dims after ${retries + 1} attempts');
  }

  // Fetch dims data from /dims/{type} endpoint (standard or custom) - DEPRECATED, use fetchAllDims instead
  Future<List<dynamic>> fetchDims(String type) async {
    try {
      print('Fetching dims: $type');
      final response = await _dio.get('dims/$type');
      
      print('Dims response status: ${response.statusCode}');
      print('Dims response data: ${response.data}');
      
      if (response.statusCode == 200) {
        if (response.data is List) {
          return List<dynamic>.from(response.data);
        } else if (response.data is Map && response.data['data'] is List) {
          return List<dynamic>.from(response.data['data']);
        }
        throw Exception('Unexpected response format: ${response.data.runtimeType}');
      } else {
        throw Exception('Server error: ${response.statusCode}');
      }
    } on DioException catch (e) {
      print('Dims DioException: ${e.type}');
      print('Dims error message: ${e.message}');
      throw Exception('Network error: ${e.message}');
    } catch (e) {
      print('Dims general error: $e');
      throw Exception('Error: $e');
    }
  }

  // Search across dims databases
  Future<List<dynamic>> searchDims(String query) async {
    try {
      print('Searching dims: $query');
      final response = await _dio.get('dims/search', queryParameters: {'query': query});
      
      print('Dims search response status: ${response.statusCode}');
      print('Dims search response data: ${response.data}');
      
      if (response.statusCode == 200) {
        if (response.data is List) {
          return List<dynamic>.from(response.data);
        } else if (response.data is Map) {
          if (response.data['results'] != null && response.data['results'] is List) {
            return List<dynamic>.from(response.data['results']);
          }
          // Combine all results from different tables
          List<dynamic> allResults = [];
          response.data.forEach((key, value) {
            if (value is List) {
              allResults.addAll(value);
            }
          });
          return allResults;
        }
        throw Exception('Unexpected search response format: ${response.data.runtimeType}');
      } else {
        throw Exception('Server error: ${response.statusCode}');
      }
    } on DioException catch (e) {
      print('Dims search DioException: ${e.type}');
      print('Dims search error message: ${e.message}');
      throw Exception('Network error: ${e.message}');
    } catch (e) {
      print('Dims search general error: $e');
      throw Exception('Error: $e');
    }
  }

  // Fetch available projects list
  Future<List<String>> fetchProjects() async {
    try {
      print('Fetching projects list...');
      final response = await _dio.get('process/projects');
      
      print('Projects response status: ${response.statusCode}');
      print('Projects response data: ${response.data}');
      print('Projects response type: ${response.data.runtimeType}');
      
      if (response.statusCode == 200) {
        if (response.data is List) {
          return List<String>.from(response.data);
        } else if (response.data is Map) {
          // If backend returns {projects: [...]} format
          if (response.data['projects'] != null && response.data['projects'] is List) {
            return List<String>.from(response.data['projects']);
          }
          // If backend returns map keys as project names
          return response.data.keys.map((k) => k.toString()).toList();
        }
        throw Exception('Unexpected response format: ${response.data.runtimeType}');
      } else {
        throw Exception('Server error: ${response.statusCode}');
      }
    } on DioException catch (e) {
      print('Projects DioException: ${e.type}');
      print('Projects error message: ${e.message}');
      throw Exception('Network error: ${e.message}');
    } catch (e) {
      print('Projects general error: $e');
      throw Exception('Error: $e');
    }
  }

  // Fetch project data for a specific project
  Future<Map<String, List<dynamic>>> fetchProjectData(String projectName) async {
    try {
      print('Fetching project data for: $projectName');
      final response = await _dio.get(
        'process/$projectName',
        options: Options(
          receiveTimeout: const Duration(minutes: 5),
          sendTimeout: const Duration(minutes: 5),
        ),
      );
      
      print('Project data response status: ${response.statusCode}');
      print('Project data response type: ${response.data.runtimeType}');
      print('Project data response: ${response.data}');
      
      if (response.statusCode == 200) {
        if (response.data is Map) {
          Map<String, List<dynamic>> result = {};
          
          // Extract the nested "data" object
          final dataMap = response.data['data'];
          
          if (dataMap == null) {
            print('⚠ No "data" key found in response');
            return result;
          }
          
          if (dataMap is! Map) {
            print('⚠ "data" is not a Map, it is ${dataMap.runtimeType}');
            return result;
          }
          
          print('Data map keys: ${dataMap.keys.toList()}');
          
          // Convert all table data to proper format
          dataMap.forEach((key, value) {
            print('Processing key: "$key", value type: ${value.runtimeType}');
            if (value is List) {
              result[key] = List<dynamic>.from(value);
              print('✓ Extracted ${result[key]!.length} items from $key');
            } else {
              print('⚠ Skipping "$key" - value is not a List, it is ${value.runtimeType}');
            }
          });
          
          print('Final result keys: ${result.keys.toList()}');
          return result;
        }
        throw Exception('Unexpected response format: ${response.data.runtimeType}');
      } else {
        throw Exception('Server error: ${response.statusCode}');
      }
    } on DioException catch (e) {
      print('Project data DioException: ${e.type}');
      print('Project data error message: ${e.message}');
      
      if (e.type == DioExceptionType.connectionTimeout) {
        throw Exception('Connection timeout. Please check your internet connection.');
      } else if (e.type == DioExceptionType.receiveTimeout) {
        throw Exception('Server timeout. Please try again later.');
      } else {
        throw Exception('Network error: ${e.message}');
      }
    } catch (e) {
      print('Project data general error: $e');
      throw Exception('Error: $e');
    }
  }

  // Search process data
  Future<List<dynamic>> searchProcess(String query) async {
    try {
      print('Searching process: $query');
      final response = await _dio.get('process/search', queryParameters: {'query': query});
      
      print('Process search response status: ${response.statusCode}');
      
      if (response.statusCode == 200) {
        if (response.data is List) {
          return List<dynamic>.from(response.data);
        } else if (response.data is Map) {
          // If backend returns {results: [...]} format
          if (response.data['results'] != null && response.data['results'] is List) {
            return List<dynamic>.from(response.data['results']);
          }
          // Combine all results from different tables
          List<dynamic> allResults = [];
          response.data.forEach((key, value) {
            if (value is List) {
              allResults.addAll(value);
            }
          });
          return allResults;
        }
        throw Exception('Unexpected search response format: ${response.data.runtimeType}');
      } else {
        throw Exception('Server error: ${response.statusCode}');
      }
    } on DioException catch (e) {
      print('Process search DioException: ${e.type}');
      print('Process search error message: ${e.message}');
      throw Exception('Network error: ${e.message}');
    } catch (e) {
      print('Process search general error: $e');
      throw Exception('Error: $e');
    }
  }

  // Update color item
  Future<void> updateColor(
    String tableName,
    int colorId,
    Map<String, dynamic> updatedData,
    String changedBy,
  ) async {
    try {
      print('🔄 Updating color...');
      print('📋 Table name: $tableName');
      print('🆔 Color ID: $colorId');
      print('👤 Changed by: $changedBy');
      print('📦 Updated data: $updatedData');
      
      String endpoint = 'colors/$tableName/$colorId';
      print('🌐 Full URL: ${_dio.options.baseUrl}$endpoint?changed_by=$changedBy');
      
      final response = await _dio.put(
        endpoint,
        queryParameters: {'changed_by': changedBy},
        data: updatedData,
      );
      
      print('✅ Update response status: ${response.statusCode}');
      print('📄 Update response data: ${response.data}');
      
      if (response.statusCode != 200) {
        throw Exception('Server error: ${response.statusCode} - ${response.data}');
      }
    } on DioException catch (e) {
      print('❌ Update DioException: ${e.type}');
      print('❌ Update error message: ${e.message}');
      print('❌ Response: ${e.response?.data}');
      print('❌ Status code: ${e.response?.statusCode}');
      print('❌ Request URL: ${e.requestOptions.uri}');
      throw Exception('Network error: ${e.message}');
    } catch (e) {
      print('❌ Update general error: $e');
      throw Exception('Error: $e');
    }
  }

  // Get color history
  Future<List<Map<String, dynamic>>> getColorHistory(
    String tableName,
    int colorId,
  ) async {
    try {
      print('Getting color history: $tableName/$colorId');
      final response = await _dio.get('colors/$tableName/$colorId/history');
      
      print('History response status: ${response.statusCode}');
      
      if (response.statusCode == 200) {
        if (response.data is List) {
          return List<Map<String, dynamic>>.from(response.data);
        }
        throw Exception('Unexpected history response format: ${response.data.runtimeType}');
      } else {
        throw Exception('Server error: ${response.statusCode}');
      }
    } on DioException catch (e) {
      print('History DioException: ${e.type}');
      print('History error message: ${e.message}');
      throw Exception('Network error: ${e.message}');
    } catch (e) {
      print('History general error: $e');
      throw Exception('Error: $e');
    }
  }

  // Get all colors history across all tables with filters and pagination
  Future<Map<String, dynamic>> getAllColorsHistory({
    int limit = 50,
    int offset = 0,
    String? tableFilter,
    String? actionFilter,
    String? changedByFilter,
  }) async {
    try {
      print('Getting all colors history...');
      
      Map<String, dynamic> queryParams = {
        'limit': limit.toString(),
        'offset': offset.toString(),
      };
      
      if (tableFilter != null && tableFilter.isNotEmpty && tableFilter != 'all') {
        queryParams['table_filter'] = tableFilter;
      }
      
      if (actionFilter != null && actionFilter.isNotEmpty && actionFilter != 'all') {
        queryParams['action_filter'] = actionFilter;
      }
      
      if (changedByFilter != null && changedByFilter.isNotEmpty) {
        queryParams['changed_by_filter'] = changedByFilter;
      }
      
      print('Query params: $queryParams');
      
      final response = await _dio.get(
        'colors/history/all',
        queryParameters: queryParams,
      );
      
      print('All history response status: ${response.statusCode}');
      
      if (response.statusCode == 200) {
        if (response.data is Map) {
          return Map<String, dynamic>.from(response.data);
        }
        throw Exception('Unexpected all history response format: ${response.data.runtimeType}');
      } else {
        throw Exception('Server error: ${response.statusCode}');
      }
    } on DioException catch (e) {
      print('All history DioException: ${e.type}');
      print('All history error message: ${e.message}');
      throw Exception('Network error: ${e.message}');
    } catch (e) {
      print('All history general error: $e');
      throw Exception('Error: $e');
    }
  }

  // Get last update information
  Future<Map<String, dynamic>> getLastUpdateInfo([String? category]) async {
    try {
      print('Fetching last update info for category: ${category ?? 'general'}');
      
      final queryParams = <String, dynamic>{};
      if (category != null) {
        queryParams['category'] = category;
      }
      
      final url = 'last-update${queryParams.isNotEmpty ? '?${queryParams.entries.map((e) => '${e.key}=${e.value}').join('&')}' : ''}';
      print('API URL: ${_dio.options.baseUrl}$url');
      
      final response = await _dio.get('last-update', queryParameters: queryParams);
      
      print('Last update response status: ${response.statusCode}');
      print('Last update response data: ${response.data}');
      print('Last update response data type: ${response.data.runtimeType}');
      if (response.data is Map) {
        print('Response keys: ${response.data.keys.toList()}');
        print('last_update field: ${response.data['last_update']}');
      }
      
      if (response.statusCode == 200) {
        if (response.data is Map) {
          return Map<String, dynamic>.from(response.data);
        }
        throw Exception('Unexpected last update response format: ${response.data.runtimeType}');
      } else {
        throw Exception('Server error: ${response.statusCode}');
      }
    } on DioException catch (e) {
      print('Last update DioException: ${e.type}');
      print('Last update error message: ${e.message}');
      print('Last update response: ${e.response?.data}');
      throw Exception('Network error: ${e.message}');
    } catch (e) {
      print('Last update general error: $e');
      throw Exception('Error: $e');
    }
  }

  // ======== DRAWINGS UPLOAD & UPDATE METHODS ========
  
  // Upload multiple drawings (Web Compatible)
  Future<Map<String, dynamic>> uploadDrawingsFromFiles(List files) async {
    try {
      var formData = FormData();
      
      // Add multiple files to FormData (Web Compatible)
      for (var file in files) {
        if (file.bytes != null) { // Web platform
          formData.files.add(MapEntry(
            'files', 
            MultipartFile.fromBytes(
              file.bytes!,
              filename: file.name,
            )
          ));
        } else if (file.path != null) { // Mobile/Desktop platform
          formData.files.add(MapEntry(
            'files', 
            await MultipartFile.fromFile(file.path!, filename: file.name)
          ));
        } else {
          throw Exception('File ${file.name} has no bytes or path available');
        }
      }
      
      print('Uploading ${files.length} drawings...');
      
      final response = await _dio.post(
        'drawings/upload',  // Exact backend endpoint
        data: formData,
        options: Options(
          contentType: 'multipart/form-data',
          receiveTimeout: const Duration(minutes: 10), // Extended timeout for file uploads
        ),
      );
      
      if (response.statusCode == 200) {
        print('Upload successful: ${response.data}');
        return response.data;
      } else {
        throw Exception('Upload failed with status: ${response.statusCode}');
      }
    } on DioException catch (e) {
      print('Upload DioException: ${e.type}');
      print('Upload error message: ${e.message}');
      print('Upload response: ${e.response?.data}');
      throw Exception('Upload error: ${e.message}');
    } catch (e) {
      print('Upload general error: $e');
      throw Exception('Upload error: $e');
    }
  }
  
  // Search drawings by name (uses working search endpoint)
  Future<List<Map<String, dynamic>>> searchDrawings(String query, {int limit = 10}) async {
    try {
      print('Searching drawings: $query');
      final response = await _dio.get(
        'search',  // Use the working search endpoint (same as main search)
        queryParameters: {
          'query': query,
        },
      );
      
      if (response.statusCode == 200) {
        // The original search returns a list directly
        if (response.data is List) {
          final results = List<Map<String, dynamic>>.from(response.data);
          print('Found ${results.length} drawings');
          return results;
        } else {
          print('Unexpected response format: ${response.data}');
          return [];
        }
      } else {
        throw Exception('Search failed with status: ${response.statusCode}');
      }
    } on DioException catch (e) {
      print('Search drawings DioException: ${e.type}');
      print('Search drawings error: ${e.message}');
      throw Exception('Search error: ${e.message}');
    } catch (e) {
      print('Search drawings general error: $e');
      throw Exception('Search error: $e');
    }
  }
  
  // Update (replace) a specific drawing (Web Compatible)
  Future<Map<String, dynamic>> updateDrawingFromFile(int drawingId, dynamic platformFile) async {
    try {
      late MultipartFile multipartFile;
      
      if (platformFile.bytes != null) { // Web platform
        multipartFile = MultipartFile.fromBytes(
          platformFile.bytes!,
          filename: platformFile.name,
        );
      } else if (platformFile.path != null) { // Mobile/Desktop platform
        multipartFile = await MultipartFile.fromFile(
          platformFile.path!, 
          filename: platformFile.name
        );
      } else {
        throw Exception('File ${platformFile.name} has no bytes or path available');
      }
      
      var formData = FormData.fromMap({
        'file': multipartFile
      });
      
      print('Updating drawing ID: $drawingId with file: ${platformFile.name}');
      
      final response = await _dio.post(
        'drawings/update/$drawingId',  // Exact backend endpoint
        data: formData,
        options: Options(
          contentType: 'multipart/form-data',
          receiveTimeout: const Duration(minutes: 10), // Extended timeout for file uploads
        ),
      );
      
      if (response.statusCode == 200) {
        print('Drawing update successful: ${response.data}');
        return response.data;
      } else {
        throw Exception('Update failed with status: ${response.statusCode}');
      }
    } on DioException catch (e) {
      print('Update drawing DioException: ${e.type}');
      print('Update drawing error: ${e.message}');
      print('Update drawing response: ${e.response?.data}');
      throw Exception('Update error: ${e.message}');
    } catch (e) {
      print('Update drawing general error: $e');
      throw Exception('Update error: $e');
    }
  }

  // Delete a specific drawing (from both GCS and index)
  Future<Map<String, dynamic>> deleteDrawing(int drawingId) async {
    try {
      print('Deleting drawing with ID: $drawingId');
      final response = await _dio.delete('drawings/$drawingId');
      
      if (response.statusCode == 200) {
        print('Drawing deleted successfully');
        return {
          'success': true,
          'message': 'Drawing deleted successfully',
          'data': response.data,
        };
      } else {
        throw Exception('Delete failed with status: ${response.statusCode}');
      }
    } on DioException catch (e) {
      print('Delete drawing DioException: ${e.type}');
      print('Delete drawing error: ${e.message}');
      print('Delete drawing response: ${e.response?.data}');
      throw Exception('Delete error: ${e.message}');
    } catch (e) {
      print('Delete drawing general error: $e');
      throw Exception('Delete error: $e');
    }
  }

  // ======== LOGO / LAMP COLOR METHODS ========

  // Search logo color by item main color
  Future<List<dynamic>> searchLogoColor(String query) async {
    final trimmed = query.trim();
    if (trimmed.isEmpty) return [];
    try {
      final response = await _dio.get(
        'colors/logo/search',
        queryParameters: {'query': trimmed},
      );
      if (response.statusCode == 200 && response.data is List) {
        return List<dynamic>.from(response.data);
      }
      throw Exception('Unexpected search response format: ${response.data.runtimeType}');
    } on DioException catch (e) {
      print('Logo search DioException: ${e.type} ${e.message}');
      throw Exception('Network error: ${e.message}');
    } catch (e) {
      throw Exception('Error: $e');
    }
  }

  // Get all logo color mappings
  Future<List<dynamic>> fetchLogoColors() async {
    try {
      final response = await _dio.get('colors/logo_color');
      if (response.statusCode == 200 && response.data is List) {
        return List<dynamic>.from(response.data);
      }
      throw Exception('Unexpected response format: ${response.data.runtimeType}');
    } on DioException catch (e) {
      print('Logo colors DioException: ${e.type} ${e.message}');
      throw Exception('Network error: ${e.message}');
    } catch (e) {
      throw Exception('Error: $e');
    }
  }

  // Upload TLC LOGO COLOR LIST Excel file
  Future<Map<String, dynamic>> uploadLogoColorExcel(PlatformFile file) async {
    try {
      MultipartFile multipartFile;
      if (kIsWeb) {
        if (file.bytes == null) {
          return {'success': false, 'error': 'File bytes not available'};
        }
        multipartFile = MultipartFile.fromBytes(file.bytes!, filename: file.name);
      } else {
        if (file.path == null) {
          return {'success': false, 'error': 'File path not available'};
        }
        multipartFile = await MultipartFile.fromFile(file.path!, filename: file.name);
      }

      FormData formData = FormData.fromMap({'file': multipartFile});

      final response = await _dio.post(
        'upload-logo-colors-excel',
        data: formData,
        options: Options(
          contentType: 'multipart/form-data',
          receiveTimeout: const Duration(minutes: 5),
        ),
      );

      if (response.statusCode == 200 && response.data is Map) {
        return Map<String, dynamic>.from(response.data);
      }
      return {
        'success': false,
        'error': 'Server returned status ${response.statusCode}',
      };
    } on DioException catch (e) {
      print('Logo upload DioException: ${e.type} ${e.message}');
      return {'success': false, 'error': e.message ?? 'Network error occurred'};
    } catch (e) {
      return {'success': false, 'error': e.toString()};
    }
  }

  // ======== QC STANDARDS METHODS ========

  String _qcErrorMessage(DioException e) {
    final data = e.response?.data;
    if (data is Map && data['detail'] != null) return data['detail'].toString();
    return 'Network error: ${e.message}';
  }

  Future<List<Map<String, dynamic>>> qcSuggest(String query) async {
    try {
      final response = await _dio.get('qc/suggest', queryParameters: {'q': query});
      return List<Map<String, dynamic>>.from(response.data);
    } on DioException catch (e) {
      throw Exception(_qcErrorMessage(e));
    }
  }

  Future<Map<String, dynamic>> qcStandards(String name, String type) async {
    try {
      final response = await _dio.get(
        'qc/standards',
        queryParameters: {'name': name, 'type': type},
      );
      return Map<String, dynamic>.from(response.data);
    } on DioException catch (e) {
      throw Exception(_qcErrorMessage(e));
    }
  }

  Future<String?> qcImageUrl(String ref) async {
    try {
      final response = await _dio.get(
        'qc/image',
        queryParameters: {'ref': ref},
        options: Options(validateStatus: (status) => status != null && status < 500),
      );
      if (response.statusCode == 200) return response.data['url'] as String?;
      return null;
    } on DioException catch (e) {
      throw Exception(_qcErrorMessage(e));
    }
  }

  Future<Map<String, dynamic>> uploadQcFile(String endpoint, PlatformFile file) async {
    try {
      final MultipartFile multipartFile;
      if (file.bytes != null) {
        multipartFile = MultipartFile.fromBytes(file.bytes!, filename: file.name);
      } else if (file.path != null) {
        multipartFile = await MultipartFile.fromFile(file.path!, filename: file.name);
      } else {
        throw Exception('File ${file.name} has no bytes or path available');
      }
      final response = await _dio.post(
        endpoint,
        data: FormData.fromMap({'file': multipartFile}),
        options: Options(
          contentType: 'multipart/form-data',
          receiveTimeout: const Duration(minutes: 10),
        ),
      );
      return Map<String, dynamic>.from(response.data);
    } on DioException catch (e) {
      throw Exception(_qcErrorMessage(e));
    }
  }

  // Daily defect: the photos are already resized JPEG bytes
  Future<void> createDailyDefect({
    required Map<String, String> fields,
    required List<Uint8List> photos,
  }) async {
    try {
      final form = FormData.fromMap({
        ...fields,
        'photos': [
          for (var i = 0; i < photos.length; i++) MultipartFile.fromBytes(photos[i], filename: 'photo_${i + 1}.jpg'),
        ],
      });
      await _dio.post(
        'qc/daily-defects',
        data: form,
        options: Options(
          contentType: 'multipart/form-data',
          receiveTimeout: const Duration(minutes: 5),
        ),
      );
    } on DioException catch (e) {
      throw Exception(errorMessage(e));
    }
  }

  // Returns the .xlsx bytes. A range with no defects comes back as a 404 with the message to show.
  Future<Uint8List> exportDailyDefects({
    required DateTime from,
    required DateTime to,
  }) async {
    try {
      final response = await _dio.get<List<int>>(
        'qc/daily-defects/export',
        queryParameters: {'from': isoDefectDate(from), 'to': isoDefectDate(to)},
        options: Options(
          responseType: ResponseType.bytes,
        ),
      );
      return Uint8List.fromList(response.data!);
    } on DioException catch (e) {
      throw Exception(errorMessage(e));
    }
  }
}