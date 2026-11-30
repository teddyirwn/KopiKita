import 'dart:convert';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import '../../features/auth/models/user_model.dart';
import '../../features/catalog/models/category_model.dart';
import '../../features/catalog/models/menu_model.dart';
import '../../features/catalog/models/outlet_model.dart';
import '../../features/notifications/models/device_token_model.dart';
import '../../features/orders/models/order_item_model.dart';
import '../../features/orders/models/order_model.dart';
import '../../features/orders/models/order_status.dart';
import '../config/app_config.dart';
import 'api_exception.dart';
import 'api_response.dart';

class AuthSessionData {
  const AuthSessionData({required this.token, required this.user});

  factory AuthSessionData.fromJson(Map<String, dynamic> json) {
    final userJson = json['user'];
    if (userJson is! Map<String, dynamic>) {
      throw const ApiException(
        statusCode: 500,
        code: 'INVALID_RESPONSE',
        message: 'Data pengguna tidak valid pada respons server.',
      );
    }
    return AuthSessionData(
      token: json['token'] as String? ?? '',
      user: UserModel.fromJson(userJson),
    );
  }

  final String token;
  final UserModel user;
}

class ForgotPasswordData {
  const ForgotPasswordData({
    required this.expiresIn,
    required this.resendAfter,
  });

  factory ForgotPasswordData.fromJson(Map<String, dynamic> json) {
    return ForgotPasswordData(
      expiresIn: (json['expires_in'] as num?)?.toInt() ?? 600,
      resendAfter: (json['resend_after'] as num?)?.toInt() ?? 60,
    );
  }

  final int expiresIn;
  final int resendAfter;
}

class _MockOtpRecord {
  const _MockOtpRecord({
    required this.code,
    required this.expiresAt,
    required this.attempts,
  });

  final String code;
  final DateTime expiresAt;
  final int attempts;

  _MockOtpRecord copyWith({int? attempts, DateTime? expiresAt}) {
    return _MockOtpRecord(
      code: code,
      expiresAt: expiresAt ?? this.expiresAt,
      attempts: attempts ?? this.attempts,
    );
  }
}

class _MockUserRecord {
  const _MockUserRecord({required this.user, required this.password});

  final UserModel user;
  final String password;

  _MockUserRecord copyWith({UserModel? user, String? password}) {
    return _MockUserRecord(
      user: user ?? this.user,
      password: password ?? this.password,
    );
  }
}

class _MockMenuSeed {
  const _MockMenuSeed({
    required this.id,
    required this.categoryId,
    required this.code,
    required this.name,
    required this.description,
    required this.imageUrl,
    required this.basePrice,
  });

  final int id;
  final int categoryId;
  final String code;
  final String name;
  final String description;
  final String? imageUrl;
  final int basePrice;
}

class _MockDeviceTokenRecord {
  const _MockDeviceTokenRecord({
    required this.id,
    required this.userId,
    required this.token,
    required this.platform,
    required this.lastUsedAt,
  });

  final int id;
  final int userId;
  final String token;
  final String platform;
  final String lastUsedAt;
}

/// Central HTTP + In-App Mock API client for KopiKita `/api/v1`.
class ApiClient {
  ApiClient({
    required this.config,
    http.Client? httpClient,
    DateTime Function()? nowProvider,
    Map<int, bool>? mockOutletOpenOverrides,
    Set<String>? mockUnavailableKeys,
  }) : _httpClient = httpClient ?? http.Client(),
       _nowProvider = nowProvider ?? DateTime.now,
       _mockOutletOpenOverrides = Map<int, bool>.from(
         mockOutletOpenOverrides ?? const <int, bool>{},
       ),
       _mockUnavailableKeys = Set<String>.from(
         mockUnavailableKeys ?? const <String>{'1_10', '2_7'},
       );

  static const String _pickupCodeAlphabet = 'ABCDEFGHJKMNPQRSTUVWXYZ23456789';

  final AppConfig config;
  final http.Client _httpClient;
  final DateTime Function() _nowProvider;
  final Map<int, bool> _mockOutletOpenOverrides;
  final Set<String> _mockUnavailableKeys;
  final Random _random = Random();

  /// Overrides outlet open/closed status in in-app mock mode (`BR-07`).
  void setMockOutletOpen(int outletId, bool isOpen) {
    _mockOutletOpenOverrides[outletId] = isOpen;
  }

  /// Overrides per-outlet menu availability in in-app mock mode (`BR-04`).
  void setMockMenuAvailability({
    required int outletId,
    required int menuId,
    required bool isAvailable,
  }) {
    final key = '${outletId}_$menuId';
    if (isAvailable) {
      _mockUnavailableKeys.remove(key);
    } else {
      _mockUnavailableKeys.add(key);
    }
  }

  // In-memory mock store synced with `mock-api/server.php` and PRD §7.4.
  final List<_MockUserRecord> _mockUsers = <_MockUserRecord>[
    const _MockUserRecord(
      user: UserModel(
        id: 1,
        name: 'Budi Santoso',
        email: 'customer1@kopikita.test',
        phoneNumber: '081234567890',
        role: 'customer',
      ),
      password: 'password',
    ),
    const _MockUserRecord(
      user: UserModel(
        id: 2,
        name: 'Barista Sudirman',
        email: 'barista.sudirman@kopikita.test',
        phoneNumber: null,
        role: 'barista',
        outletId: 1,
      ),
      password: 'password',
    ),
    const _MockUserRecord(
      user: UserModel(
        id: 3,
        name: 'Barista Kuningan',
        email: 'barista.kuningan@kopikita.test',
        phoneNumber: null,
        role: 'barista',
        outletId: 2,
      ),
      password: 'password',
    ),
    const _MockUserRecord(
      user: UserModel(
        id: 4,
        name: 'Admin KopiKita',
        email: 'admin@kopikita.test',
        phoneNumber: null,
        role: 'admin',
      ),
      password: 'password',
    ),
  ];

  final Map<String, int> _mockTokens = <String, int>{};
  final Map<String, _MockDeviceTokenRecord> _mockDeviceTokens =
      <String, _MockDeviceTokenRecord>{};
  final Map<String, _MockOtpRecord> _mockOtps = <String, _MockOtpRecord>{};
  final List<OrderModel> _mockOrders = <OrderModel>[];
  int _nextMockUserId = 15;
  int _nextMockOrderId = 201;
  int _nextMockDeviceTokenId = 1;
  int _mockTokenCounter = 1;

  List<OrderModel> get mockOrders => List<OrderModel>.unmodifiable(_mockOrders);

  @visibleForTesting
  Map<String, int> get debugMockDeviceTokenOwners =>
      Map<String, int>.unmodifiable(<String, int>{
        for (final entry in _mockDeviceTokens.entries)
          entry.key: entry.value.userId,
      });

  @visibleForTesting
  String? debugMockOtpFor(String email) {
    return _mockOtps[email.trim().toLowerCase()]?.code;
  }

  @visibleForTesting
  void expireMockOtpFor(String email) {
    final key = email.trim().toLowerCase();
    final existing = _mockOtps[key];
    if (existing != null) {
      _mockOtps[key] = existing.copyWith(
        expiresAt: _nowProvider().subtract(const Duration(seconds: 1)),
      );
    }
  }

  /// Updates an in-app mock order's status for testing/dev simulation.
  void setMockOrderStatus(
    int orderId,
    OrderStatus status, {
    String? cancelReason,
  }) {
    final index = _mockOrders.indexWhere((order) => order.id == orderId);
    if (index == -1) {
      return;
    }
    final existing = _mockOrders[index];
    _mockOrders[index] = existing.copyWith(
      status: status,
      cancelReason: status == OrderStatus.dibatalkan
          ? (cancelReason ?? existing.cancelReason ?? 'Dibatalkan oleh barista')
          : existing.cancelReason,
      cancelledAt: status == OrderStatus.dibatalkan
          ? (existing.cancelledAt ?? _currentWibIso())
          : existing.cancelledAt,
    );
  }

  static const List<OutletModel> _mockOutlets = <OutletModel>[
    OutletModel(
      id: 1,
      code: 'OUT-01',
      name: 'KopiKita Sudirman Plaza',
      locationDetail: 'Lobby Utara, Gedung Sudirman Plaza',
      openTime: '07:00:00',
      closeTime: '17:00:00',
      isOpenNow: true,
    ),
    OutletModel(
      id: 2,
      code: 'OUT-02',
      name: 'KopiKita Kuningan Tower',
      locationDetail: 'Lt. 2 Food Promenade, Menara Kuningan',
      openTime: '07:00:00',
      closeTime: '17:00:00',
      isOpenNow: true,
    ),
    OutletModel(
      id: 3,
      code: 'OUT-03',
      name: 'KopiKita SCBD Hub',
      locationDetail: 'Lt. Mezzanine, Gedung SCBD Office Hub',
      openTime: '07:00:00',
      closeTime: '17:00:00',
      isOpenNow: true,
    ),
  ];

  static const List<CategoryModel> _mockCategories = <CategoryModel>[
    CategoryModel(
      id: 1,
      slug: 'kopi-susu',
      name: 'Kopi Susu',
      icon: 'coffee',
      sortOrder: 1,
    ),
    CategoryModel(
      id: 2,
      slug: 'kopi-klasik',
      name: 'Kopi Klasik',
      icon: 'coffee-bean',
      sortOrder: 2,
    ),
    CategoryModel(
      id: 3,
      slug: 'non-kopi',
      name: 'Non-Kopi',
      icon: 'cup-soda',
      sortOrder: 3,
    ),
    CategoryModel(
      id: 4,
      slug: 'roti-camilan',
      name: 'Roti & Camilan',
      icon: 'croissant',
      sortOrder: 4,
    ),
  ];

  static const List<_MockMenuSeed> _mockMenus = <_MockMenuSeed>[
    _MockMenuSeed(
      id: 1,
      categoryId: 1,
      code: 'MN-01',
      name: 'Es Kopi Susu Gula Aren',
      description: 'Espresso house blend, susu segar, dan gula aren organik.',
      imageUrl: 'https://placehold.co/400x300/png?text=Es+Kopi+Susu+Gula+Aren',
      basePrice: 22000,
    ),
    _MockMenuSeed(
      id: 2,
      categoryId: 1,
      code: 'MN-02',
      name: 'Kopi Susu Pandan',
      description: 'Kopi susu creamy dengan sirup ekstrak pandan alami.',
      imageUrl: 'https://placehold.co/400x300/png?text=Kopi+Susu+Pandan',
      basePrice: 24000,
    ),
    _MockMenuSeed(
      id: 3,
      categoryId: 1,
      code: 'MN-03',
      name: 'Kopi Susu Hazelnut',
      description:
          'Perpaduan espresso, susu full cream, dan aroma hazelnut panggang.',
      imageUrl: 'https://placehold.co/400x300/png?text=Kopi+Susu+Hazelnut',
      basePrice: 25000,
    ),
    _MockMenuSeed(
      id: 4,
      categoryId: 2,
      code: 'MN-04',
      name: 'Iced Americano',
      description: 'Double shot espresso dengan air dingin yang menyegarkan.',
      imageUrl: 'https://placehold.co/400x300/png?text=Iced+Americano',
      basePrice: 18000,
    ),
    _MockMenuSeed(
      id: 5,
      categoryId: 2,
      code: 'MN-05',
      name: 'Hot Cappuccino',
      description:
          'Espresso seimbang dengan steamed milk dan microfoam lembut.',
      imageUrl: 'https://placehold.co/400x300/png?text=Hot+Cappuccino',
      basePrice: 23000,
    ),
    _MockMenuSeed(
      id: 6,
      categoryId: 2,
      code: 'MN-06',
      name: 'Iced Cafe Latte',
      description:
          'Double shot espresso dengan susu segar dingin tanpa pemanis.',
      imageUrl: 'https://placehold.co/400x300/png?text=Iced+Cafe+Latte',
      basePrice: 24000,
    ),
    _MockMenuSeed(
      id: 7,
      categoryId: 3,
      code: 'MN-07',
      name: 'Iced Matcha Latte',
      description: 'Bubuk matcha premium Uji dicampur susu segar dingin.',
      imageUrl: 'https://placehold.co/400x300/png?text=Iced+Matcha+Latte',
      basePrice: 26000,
    ),
    _MockMenuSeed(
      id: 8,
      categoryId: 3,
      code: 'MN-08',
      name: 'Dark Chocolate Iced',
      description: 'Cokelat hitam pekat disajikan dingin dengan susu creamy.',
      imageUrl: 'https://placehold.co/400x300/png?text=Dark+Chocolate+Iced',
      basePrice: 24000,
    ),
    _MockMenuSeed(
      id: 9,
      categoryId: 3,
      code: 'MN-09',
      name: 'Lychee Iced Tea',
      description: 'Teh hitam seduh dingin dengan sirup dan buah leci utuh.',
      imageUrl: 'https://placehold.co/400x300/png?text=Lychee+Iced+Tea',
      basePrice: 20000,
    ),
    _MockMenuSeed(
      id: 10,
      categoryId: 4,
      code: 'MN-10',
      name: 'Butter Croissant',
      description:
          'Pastry renyah berlapis dengan mentega Prancis panggang hangat.',
      imageUrl: 'https://placehold.co/400x300/png?text=Butter+Croissant',
      basePrice: 22000,
    ),
    _MockMenuSeed(
      id: 11,
      categoryId: 4,
      code: 'MN-11',
      name: 'Chocolate Danish',
      description: 'Pastry manis berlapis isi dark chocolate stick.',
      imageUrl: 'https://placehold.co/400x300/png?text=Chocolate+Danish',
      basePrice: 24000,
    ),
    _MockMenuSeed(
      id: 12,
      categoryId: 4,
      code: 'MN-12',
      name: 'Smoked Beef & Cheese Sandwich',
      description:
          'Roti panggang isi daging asap, keju cheddar, dan saus mayo.',
      imageUrl: 'https://placehold.co/400x300/png?text=Smoked+Beef+Sandwich',
      basePrice: 28000,
    ),
  ];

  Future<ApiResponse<AuthSessionData>> register({
    required String name,
    required String email,
    required String phoneNumber,
    required String password,
  }) async {
    if (config.useMockApi) {
      return _mockRegister(
        name: name,
        email: email,
        phoneNumber: phoneNumber,
        password: password,
      );
    }

    final json = await _sendJson(
      method: 'POST',
      path: '/auth/register',
      body: <String, dynamic>{
        'name': name.trim(),
        'email': email.trim(),
        'phone_number': phoneNumber.trim(),
        'password': password,
      },
    );

    return ApiResponse.fromEnvelope<AuthSessionData>(
      json,
      (data) => AuthSessionData.fromJson(data as Map<String, dynamic>),
    );
  }

  Future<ApiResponse<AuthSessionData>> login({
    required String email,
    required String password,
  }) async {
    if (config.useMockApi) {
      return _mockLogin(email: email, password: password);
    }

    final json = await _sendJson(
      method: 'POST',
      path: '/auth/login',
      body: <String, dynamic>{'email': email.trim(), 'password': password},
    );

    final response = ApiResponse.fromEnvelope<AuthSessionData>(
      json,
      (data) => AuthSessionData.fromJson(data as Map<String, dynamic>),
    );

    if (!response.data.user.isCustomer) {
      throw const ApiException(
        statusCode: 403,
        code: 'FORBIDDEN',
        message:
            'Akun staf (barista/admin) hanya dapat masuk melalui Dashboard Web KopiKita.',
      );
    }

    return response;
  }

  Future<ApiResponse<void>> logout(String token) async {
    if (config.useMockApi) {
      _mockTokens.remove(token);
      return ApiResponse<void>(
        success: true,
        message: 'Logout berhasil',
        rawServerTime: _currentWibIso(),
        data: null,
      );
    }

    final json = await _sendJson(
      method: 'POST',
      path: '/auth/logout',
      token: token,
    );

    return ApiResponse.fromEnvelope<void>(json, (_) {});
  }

  Future<ApiResponse<UserModel>> getMe(String token) async {
    if (config.useMockApi) {
      return _mockGetMe(token);
    }

    final json = await _sendJson(method: 'GET', path: '/auth/me', token: token);

    final response = ApiResponse.fromEnvelope<UserModel>(
      json,
      (data) => UserModel.fromJson(data as Map<String, dynamic>),
    );

    if (!response.data.isCustomer) {
      throw const ApiException(
        statusCode: 403,
        code: 'FORBIDDEN',
        message:
            'Akun staf (barista/admin) hanya dapat mengakses Dashboard Web KopiKita.',
      );
    }

    return response;
  }

  Future<ApiResponse<List<OutletModel>>> getOutlets(String token) async {
    if (config.useMockApi) {
      return _mockGetOutlets(token);
    }

    final json = await _sendJson(method: 'GET', path: '/outlets', token: token);

    return ApiResponse.fromEnvelope<List<OutletModel>>(json, (data) {
      if (data is! List<dynamic>) {
        throw const ApiException(
          statusCode: 500,
          code: 'INVALID_RESPONSE',
          message: 'Format daftar outlet tidak valid pada respons server.',
        );
      }
      return data
          .whereType<Map<String, dynamic>>()
          .map(OutletModel.fromJson)
          .toList(growable: false);
    });
  }

  Future<ApiResponse<List<CategoryModel>>> getCategories(String token) async {
    if (config.useMockApi) {
      return _mockGetCategories(token);
    }

    final json = await _sendJson(
      method: 'GET',
      path: '/categories',
      token: token,
    );

    return ApiResponse.fromEnvelope<List<CategoryModel>>(json, (data) {
      if (data is! List<dynamic>) {
        throw const ApiException(
          statusCode: 500,
          code: 'INVALID_RESPONSE',
          message: 'Format daftar kategori tidak valid pada respons server.',
        );
      }
      final parsed = data
          .whereType<Map<String, dynamic>>()
          .map(CategoryModel.fromJson)
          .toList(growable: true);
      parsed.sort((a, b) => a.sortOrder.compareTo(b.sortOrder));
      return List<CategoryModel>.unmodifiable(parsed);
    });
  }

  Future<ApiResponse<OutletMenuCatalog>> getOutletMenus({
    required String token,
    required int outletId,
    int? categoryId,
    String? search,
  }) async {
    if (config.useMockApi) {
      return _mockGetOutletMenus(
        token: token,
        outletId: outletId,
        categoryId: categoryId,
        search: search,
      );
    }

    final trimmedSearch = search?.trim();
    final queryParams = <String, String>{
      if (categoryId != null) 'category_id': categoryId.toString(),
      if (trimmedSearch != null && trimmedSearch.isNotEmpty)
        'search': trimmedSearch,
    };

    final json = await _sendJson(
      method: 'GET',
      path: '/outlets/$outletId/menus',
      token: token,
      queryParameters: queryParams.isEmpty ? null : queryParams,
    );

    return ApiResponse.fromEnvelope<OutletMenuCatalog>(json, (data) {
      if (data is! Map<String, dynamic>) {
        throw const ApiException(
          statusCode: 500,
          code: 'INVALID_RESPONSE',
          message: 'Format katalog menu tidak valid pada respons server.',
        );
      }
      return OutletMenuCatalog.fromJson(data);
    });
  }

  Future<ApiResponse<List<OrderModel>>> getOrders({
    required String token,
    String? scope,
  }) async {
    if (config.useMockApi) {
      return _mockGetOrders(token: token, scope: scope);
    }

    final normalizedScope = scope?.trim().toLowerCase();
    final queryParams = (normalizedScope != null && normalizedScope.isNotEmpty)
        ? <String, String>{
            // Send both `scope` (OpenAPI/Mock) and `group` (Laravel OrderController).
            'scope': normalizedScope,
            'group': normalizedScope,
          }
        : null;

    final json = await _sendJson(
      method: 'GET',
      path: '/orders',
      token: token,
      queryParameters: queryParams,
    );

    return ApiResponse.fromEnvelope<List<OrderModel>>(json, (data) {
      if (data is! List<dynamic>) {
        throw const ApiException(
          statusCode: 500,
          code: 'INVALID_RESPONSE',
          message: 'Format daftar pesanan tidak valid pada respons server.',
        );
      }
      return data
          .whereType<Map<String, dynamic>>()
          .map(OrderModel.fromJson)
          .toList(growable: false);
    });
  }

  Future<ApiResponse<OrderModel>> createOrder({
    required String token,
    required Map<String, dynamic> payload,
    String? mockScenarioOverride,
  }) async {
    if (config.useMockApi) {
      return _mockCreateOrder(
        token: token,
        payload: payload,
        mockScenarioOverride: mockScenarioOverride,
      );
    }

    final scenario = mockScenarioOverride?.trim();
    final json = await _sendJson(
      method: 'POST',
      path: '/orders',
      token: token,
      body: payload,
      extraHeaders: (scenario != null && scenario.isNotEmpty)
          ? <String, String>{'X-Mock-Scenario': scenario}
          : null,
    );

    return ApiResponse.fromEnvelope<OrderModel>(json, (data) {
      if (data is! Map<String, dynamic>) {
        throw const ApiException(
          statusCode: 500,
          code: 'INVALID_RESPONSE',
          message: 'Format data pesanan tidak valid pada respons server.',
        );
      }
      return OrderModel.fromJson(data);
    });
  }

  Future<ApiResponse<OrderModel>> getOrderDetail({
    required String token,
    required int orderId,
  }) async {
    if (config.useMockApi) {
      return _mockGetOrderDetail(token: token, orderId: orderId);
    }

    final json = await _sendJson(
      method: 'GET',
      path: '/orders/$orderId',
      token: token,
    );

    return ApiResponse.fromEnvelope<OrderModel>(json, (data) {
      if (data is! Map<String, dynamic>) {
        throw const ApiException(
          statusCode: 500,
          code: 'INVALID_RESPONSE',
          message: 'Format detail pesanan tidak valid pada respons server.',
        );
      }
      return OrderModel.fromJson(data);
    });
  }

  Future<ApiResponse<OrderModel>> cancelOrder({
    required String token,
    required int orderId,
    required String cancelReason,
    String? mockScenarioOverride,
  }) async {
    if (config.useMockApi) {
      return _mockCancelOrder(
        token: token,
        orderId: orderId,
        cancelReason: cancelReason,
        mockScenarioOverride: mockScenarioOverride,
      );
    }

    final scenario = mockScenarioOverride?.trim();
    final json = await _sendJson(
      method: 'POST',
      path: '/orders/$orderId/cancel',
      token: token,
      body: <String, dynamic>{
        'cancel_reason': cancelReason.trim(),
      },
      extraHeaders: (scenario != null && scenario.isNotEmpty)
          ? <String, String>{'X-Mock-Scenario': scenario}
          : null,
    );

    return ApiResponse.fromEnvelope<OrderModel>(json, (data) {
      if (data is! Map<String, dynamic>) {
        throw const ApiException(
          statusCode: 500,
          code: 'INVALID_RESPONSE',
          message: 'Format respons pembatalan pesanan tidak valid.',
        );
      }
      return OrderModel.fromJson(data);
    });
  }

  


  Future<ApiResponse<ForgotPasswordData>> forgotPassword({
    required String email,
    String? mockScenarioOverride,
  }) async {
    if (config.useMockApi) {
      return _mockForgotPassword(
        email: email,
        mockScenarioOverride: mockScenarioOverride,
      );
    }

    final scenario = mockScenarioOverride?.trim();
    final json = await _sendJson(
      method: 'POST',
      path: '/auth/forgot-password',
      body: <String, dynamic>{'email': email.trim()},
      extraHeaders: (scenario != null && scenario.isNotEmpty)
          ? <String, String>{'X-Mock-Scenario': scenario}
          : null,
    );

    return ApiResponse.fromEnvelope<ForgotPasswordData>(json, (data) {
      if (data is Map<String, dynamic>) {
        return ForgotPasswordData.fromJson(data);
      }
      return const ForgotPasswordData(expiresIn: 600, resendAfter: 60);
    });
  }

  Future<ApiResponse<void>> resetPassword({
    required String email,
    required String otp,
    required String password,
    required String passwordConfirmation,
    String? mockScenarioOverride,
  }) async {
    if (config.useMockApi) {
      return _mockResetPassword(
        email: email,
        otp: otp,
        password: password,
        passwordConfirmation: passwordConfirmation,
        mockScenarioOverride: mockScenarioOverride,
      );
    }

    final scenario = mockScenarioOverride?.trim();
    final json = await _sendJson(
      method: 'POST',
      path: '/auth/reset-password',
      body: <String, dynamic>{
        'email': email.trim(),
        'otp': otp.trim(),
        'password': password,
        'password_confirmation': passwordConfirmation,
      },
      extraHeaders: (scenario != null && scenario.isNotEmpty)
          ? <String, String>{'X-Mock-Scenario': scenario}
          : null,
    );

    return ApiResponse.fromEnvelope<void>(json, (_) {});
  }

  Future<ApiResponse<UserModel>> updateProfile({
    required String token,
    required String name,
    required String email,
    required String phoneNumber,
  }) async {
    if (config.useMockApi) {
      return _mockUpdateProfile(
        token: token,
        name: name,
        email: email,
        phoneNumber: phoneNumber,
      );
    }

    final json = await _sendJson(
      method: 'PUT',
      path: '/profile',
      token: token,
      body: <String, dynamic>{
        'name': name.trim(),
        'email': email.trim(),
        'phone_number': phoneNumber.trim(),
      },
    );

    return ApiResponse.fromEnvelope<UserModel>(
      json,
      (data) => UserModel.fromJson(data as Map<String, dynamic>),
    );
  }

  Future<ApiResponse<UserModel>> uploadProfilePhoto({
    required String token,
    required Uint8List bytes,
    required String filename,
    String? mockScenarioOverride,
  }) async {
    if (config.useMockApi) {
      return _mockUploadProfilePhoto(
        token: token,
        bytes: bytes,
        filename: filename,
        mockScenarioOverride: mockScenarioOverride,
      );
    }

    final scenario = mockScenarioOverride?.trim();
    final json = await _sendMultipart(
      path: '/profile/photo',
      token: token,
      fieldName: 'photo',
      bytes: bytes,
      filename: filename,
      extraHeaders: (scenario != null && scenario.isNotEmpty)
          ? <String, String>{'X-Mock-Scenario': scenario}
          : null,
    );

    return ApiResponse.fromEnvelope<UserModel>(
      json,
      (data) => UserModel.fromJson(data as Map<String, dynamic>),
    );
  }

  Future<ApiResponse<UserModel>> deleteProfilePhoto({
    required String token,
  }) async {
    if (config.useMockApi) {
      return _mockDeleteProfilePhoto(token);
    }

    final json = await _sendJson(
      method: 'DELETE',
      path: '/profile/photo',
      token: token,
    );

    return ApiResponse.fromEnvelope<UserModel>(
      json,
      (data) => UserModel.fromJson(data as Map<String, dynamic>),
    );
  }

  Future<ApiResponse<void>> changePassword({
    required String token,
    required String currentPassword,
    required String password,
    required String passwordConfirmation,
    String? mockScenarioOverride,
  }) async {
    if (config.useMockApi) {
      return _mockChangePassword(
        token: token,
        currentPassword: currentPassword,
        password: password,
        passwordConfirmation: passwordConfirmation,
        mockScenarioOverride: mockScenarioOverride,
      );
    }

    final scenario = mockScenarioOverride?.trim();
    final json = await _sendJson(
      method: 'PUT',
      path: '/profile/password',
      token: token,
      body: <String, dynamic>{
        'current_password': currentPassword,
        'password': password,
        'password_confirmation': passwordConfirmation,
      },
      extraHeaders: (scenario != null && scenario.isNotEmpty)
          ? <String, String>{'X-Mock-Scenario': scenario}
          : null,
    );

    return ApiResponse.fromEnvelope<void>(json, (_) {});
  }

  Future<ApiResponse<DeviceTokenModel>> registerDeviceToken({
    required String token,
    required String deviceToken,
    required String platform,
  }) async {
    final trimmedDeviceToken = deviceToken.trim();
    final normalizedPlatform = platform.trim().toLowerCase();

    if (config.useMockApi) {
      return _mockRegisterDeviceToken(
        token: token,
        deviceToken: trimmedDeviceToken,
        platform: normalizedPlatform,
      );
    }

    final json = await _sendJson(
      method: 'POST',
      path: '/device-tokens',
      token: token,
      body: <String, dynamic>{
        'token': trimmedDeviceToken,
        'platform': normalizedPlatform,
      },
    );

    return ApiResponse.fromEnvelope<DeviceTokenModel>(json, (data) {
      if (data is! Map<String, dynamic>) {
        throw const ApiException(
          statusCode: 500,
          code: 'INVALID_RESPONSE',
          message: 'Format respons pendaftaran device token tidak valid.',
        );
      }
      return DeviceTokenModel.fromJson(data);
    });
  }

  Future<ApiResponse<void>> unregisterDeviceToken({
    required String token,
    required String deviceToken,
  }) async {
    final trimmedDeviceToken = deviceToken.trim();

    if (config.useMockApi) {
      return _mockUnregisterDeviceToken(
        token: token,
        deviceToken: trimmedDeviceToken,
      );
    }

    final json = await _sendJson(
      method: 'DELETE',
      path: '/device-tokens',
      token: token,
      body: <String, dynamic>{'token': trimmedDeviceToken},
    );

    return ApiResponse.fromEnvelope<void>(json, (_) {});
  }

  Future<Map<String, dynamic>> _sendJson({
    required String method,
    required String path,
    String? token,
    Map<String, dynamic>? body,
    Map<String, String>? queryParameters,
    Map<String, String>? extraHeaders,
  }) async {
    final uri = config.buildUri(path, queryParameters);
    final headers = <String, String>{
      'Accept': 'application/json',
      'Content-Type': 'application/json',
      if (token != null && token.isNotEmpty) 'Authorization': 'Bearer $token',
      if (config.mockScenario != null && config.mockScenario!.isNotEmpty)
        'X-Mock-Scenario': config.mockScenario!,
      ...?extraHeaders,
    };

    late http.Response response;
    try {
      final encodedBody = body != null ? jsonEncode(body) : null;
      switch (method.toUpperCase()) {
        case 'GET':
          response = await _httpClient
              .get(uri, headers: headers)
              .timeout(const Duration(seconds: 15));
        case 'POST':
          response = await _httpClient
              .post(uri, headers: headers, body: encodedBody)
              .timeout(const Duration(seconds: 15));
        case 'PATCH':
          response = await _httpClient
              .patch(uri, headers: headers, body: encodedBody)
              .timeout(const Duration(seconds: 15));
        case 'PUT':
          response = await _httpClient
              .put(uri, headers: headers, body: encodedBody)
              .timeout(const Duration(seconds: 15));
        case 'DELETE':
          response = await _httpClient
              .delete(uri, headers: headers, body: encodedBody)
              .timeout(const Duration(seconds: 15));
        default:
          throw UnsupportedError('HTTP method $method tidak didukung.');
      }
    } catch (error) {
      throw _buildNetworkError(error);
    }

    return _decodeResponse(response);
  }

  Future<Map<String, dynamic>> _sendMultipart({
    required String path,
    required String token,
    required String fieldName,
    required Uint8List bytes,
    required String filename,
    Map<String, String>? extraHeaders,
  }) async {
    final uri = config.buildUri(path);
    final request = http.MultipartRequest('POST', uri)
      ..headers['Accept'] = 'application/json'
      ..headers['Authorization'] = 'Bearer $token';
    if (config.mockScenario != null && config.mockScenario!.isNotEmpty) {
      request.headers['X-Mock-Scenario'] = config.mockScenario!;
    }
    if (extraHeaders != null && extraHeaders.isNotEmpty) {
      request.headers.addAll(extraHeaders);
    }
    request.files.add(
      http.MultipartFile.fromBytes(fieldName, bytes, filename: filename),
    );

    late http.Response response;
    try {
      final streamed = await _httpClient
          .send(request)
          .timeout(const Duration(seconds: 20));
      response = await http.Response.fromStream(streamed);
    } catch (error) {
      throw _buildNetworkError(error);
    }

    return _decodeResponse(response);
  }

  ApiException _buildNetworkError(Object error) {
    return ApiException(
      statusCode: 0,
      code: 'NETWORK_ERROR',
      message:
          'Tidak dapat terhubung ke server API (${config.apiBaseUrl}). '
          'Aktifkan Mode Mock atau pastikan server berjalan.',
      details: error.toString(),
    );
  }

  Map<String, dynamic> _decodeResponse(http.Response response) {
    Map<String, dynamic> decoded;
    try {
      final raw = jsonDecode(response.body);
      if (raw is! Map<String, dynamic>) {
        throw const FormatException('Root JSON bukan objek.');
      }
      decoded = raw;
    } catch (_) {
      throw ApiException(
        statusCode: response.statusCode,
        code: 'INVALID_JSON',
        message: 'Respons server tidak sesuai format JSON yang diharapkan.',
      );
    }

    final isSuccessFlag = decoded['success'] as bool?;
    if (response.statusCode >= 400 || isSuccessFlag == false) {
      throw ApiException.fromResponseMap(
        statusCode: response.statusCode,
        body: decoded,
        headers: response.headers,
      );
    }

    return decoded;
  }

  Future<ApiResponse<AuthSessionData>> _mockRegister({
    required String name,
    required String email,
    required String phoneNumber,
    required String password,
  }) async {
    final normalizedEmail = email.trim().toLowerCase();
    final cleanedPhone = phoneNumber.trim().replaceAll(RegExp(r'[\s\-]'), '');

    if (name.trim().isEmpty) {
      throw const ApiException(
        statusCode: 422,
        code: 'VALIDATION_ERROR',
        message: 'Nama lengkap wajib diisi.',
        details: <String, dynamic>{'field': 'name'},
      );
    }
    if (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(normalizedEmail)) {
      throw const ApiException(
        statusCode: 422,
        code: 'VALIDATION_ERROR',
        message: 'Format email tidak valid.',
        details: <String, dynamic>{'field': 'email'},
      );
    }
    if (!RegExp(r'^(?:\+62|62|0)8[1-9][0-9]{6,11}$').hasMatch(cleanedPhone)) {
      throw const ApiException(
        statusCode: 422,
        code: 'VALIDATION_ERROR',
        message:
            'Nomor HP harus format Indonesia yang valid (mis. 081234567890).',
        details: <String, dynamic>{'field': 'phone_number'},
      );
    }
    if (password.length < 8) {
      throw const ApiException(
        statusCode: 422,
        code: 'VALIDATION_ERROR',
        message: 'Kata sandi minimal 8 karakter.',
        details: <String, dynamic>{'field': 'password'},
      );
    }

    final emailTaken = _mockUsers.any(
      (record) => record.user.email.toLowerCase() == normalizedEmail,
    );
    if (emailTaken) {
      throw const ApiException(
        statusCode: 422,
        code: 'VALIDATION_ERROR',
        message: 'Email sudah terdaftar. Silakan masuk dengan akun Anda.',
        details: <String, dynamic>{'field': 'email'},
      );
    }

    final newUser = UserModel(
      id: _nextMockUserId++,
      name: name.trim(),
      email: normalizedEmail,
      phoneNumber: cleanedPhone,
      role: 'customer',
    );
    _mockUsers.add(_MockUserRecord(user: newUser, password: password));

    final token = '${_mockTokenCounter++}|kopikita_mock_token_${newUser.id}';
    _mockTokens[token] = newUser.id;

    return ApiResponse<AuthSessionData>(
      success: true,
      message: 'Registrasi berhasil',
      rawServerTime: _currentWibIso(),
      data: AuthSessionData(token: token, user: newUser),
    );
  }

  Future<ApiResponse<AuthSessionData>> _mockLogin({
    required String email,
    required String password,
  }) async {
    final normalizedEmail = email.trim().toLowerCase();
    final matched = _mockUsers.where(
      (record) =>
          record.user.email.toLowerCase() == normalizedEmail &&
          record.password == password,
    );

    if (matched.isEmpty) {
      throw const ApiException(
        statusCode: 401,
        code: 'UNAUTHENTICATED',
        message: 'Email atau kata sandi salah.',
      );
    }

    final user = matched.first.user;
    if (!user.isCustomer) {
      throw const ApiException(
        statusCode: 403,
        code: 'FORBIDDEN',
        message:
            'Akun staf (barista/admin) hanya dapat masuk melalui Dashboard Web KopiKita.',
      );
    }

    final token = '${_mockTokenCounter++}|kopikita_mock_token_${user.id}';
    _mockTokens[token] = user.id;

    return ApiResponse<AuthSessionData>(
      success: true,
      message: 'Login berhasil',
      rawServerTime: _currentWibIso(),
      data: AuthSessionData(token: token, user: user),
    );
  }

  Future<ApiResponse<UserModel>> _mockGetMe(String token) async {
    final user = _requireMockCustomerUser(token);
    return ApiResponse<UserModel>(
      success: true,
      message: 'Profil berhasil dimuat',
      rawServerTime: _currentWibIso(),
      data: user,
    );
  }

  Future<ApiResponse<List<OutletModel>>> _mockGetOutlets(String token) async {
    _requireMockCustomerUser(token);
    final outlets = _mockOutlets
        .map(
          (outlet) => outlet.copyWith(
            isOpenNow: _mockOutletOpenOverrides[outlet.id] ?? outlet.isOpenNow,
          ),
        )
        .toList(growable: false);

    return ApiResponse<List<OutletModel>>(
      success: true,
      message: 'Daftar outlet berhasil dimuat',
      rawServerTime: _currentWibIso(),
      data: outlets,
    );
  }

  Future<ApiResponse<List<CategoryModel>>> _mockGetCategories(
    String token,
  ) async {
    _requireMockCustomerUser(token);
    final sorted = List<CategoryModel>.from(_mockCategories)
      ..sort((a, b) => a.sortOrder.compareTo(b.sortOrder));

    return ApiResponse<List<CategoryModel>>(
      success: true,
      message: 'Daftar kategori berhasil dimuat',
      rawServerTime: _currentWibIso(),
      data: List<CategoryModel>.unmodifiable(sorted),
    );
  }

  Future<ApiResponse<OutletMenuCatalog>> _mockGetOutletMenus({
    required String token,
    required int outletId,
    int? categoryId,
    String? search,
  }) async {
    _requireMockCustomerUser(token);

    final baseOutlet = _mockOutlets
        .where((outlet) => outlet.id == outletId)
        .firstOrNull;
    if (baseOutlet == null) {
      throw const ApiException(
        statusCode: 404,
        code: 'RESOURCE_NOT_FOUND',
        message: 'Outlet tidak ditemukan',
      );
    }

    final resolvedOutlet = baseOutlet.copyWith(
      isOpenNow: _mockOutletOpenOverrides[outletId] ?? baseOutlet.isOpenNow,
    );
    final categoryMap = <int, CategoryModel>{
      for (final category in _mockCategories) category.id: category,
    };
    final normalizedSearch = search?.trim().toLowerCase() ?? '';

    final menus = <MenuModel>[];
    for (final seed in _mockMenus) {
      if (categoryId != null && seed.categoryId != categoryId) {
        continue;
      }
      if (normalizedSearch.isNotEmpty &&
          !seed.name.toLowerCase().contains(normalizedSearch)) {
        continue;
      }
      menus.add(
        MenuModel(
          id: seed.id,
          code: seed.code,
          name: seed.name,
          description: seed.description,
          basePrice: seed.basePrice,
          imageUrl: seed.imageUrl,
          isAvailable: !_mockUnavailableKeys.contains('${outletId}_${seed.id}'),
          category: categoryMap[seed.categoryId]!,
        ),
      );
    }

    return ApiResponse<OutletMenuCatalog>(
      success: true,
      message: 'Katalog menu outlet berhasil dimuat',
      rawServerTime: _currentWibIso(),
      data: OutletMenuCatalog(
        outlet: resolvedOutlet,
        menus: List<MenuModel>.unmodifiable(menus),
      ),
    );
  }

  UserModel _requireMockCustomerUser(String token) {
    final userId = _mockTokens[token];
    if (userId == null) {
      // Allow persisted mock tokens after hot restart when matching seeded pattern.
      if (token.contains('kopikita_mock_token_')) {
        final idPart = int.tryParse(token.split('kopikita_mock_token_').last);
        final fallbackUser = _mockUsers
            .where((record) => record.user.id == idPart)
            .firstOrNull;
        if (fallbackUser != null && fallbackUser.user.isCustomer) {
          _mockTokens[token] = fallbackUser.user.id;
          return fallbackUser.user;
        }
      }
      throw const ApiException(
        statusCode: 401,
        code: 'UNAUTHENTICATED',
        message: 'Sesi telah berakhir. Silakan login kembali.',
      );
    }

    return _mockUsers.firstWhere((record) => record.user.id == userId).user;
  }

  Future<ApiResponse<List<OrderModel>>> _mockGetOrders({
    required String token,
    String? scope,
  }) async {
    _requireMockCustomerUser(token);
    final normalizedScope = scope?.trim().toLowerCase();
    final filtered = _mockOrders
        .where((order) {
          if (normalizedScope == 'active') {
            return order.status.isActive;
          }
          if (normalizedScope == 'history') {
            return order.status.isTerminal;
          }
          return true;
        })
        .toList(growable: false);

    return ApiResponse<List<OrderModel>>(
      success: true,
      message: 'Daftar pesanan berhasil dimuat',
      rawServerTime: _currentWibIso(),
      data: List<OrderModel>.unmodifiable(filtered.reversed),
    );
  }

  Future<ApiResponse<OrderModel>> _mockCreateOrder({
    required String token,
    required Map<String, dynamic> payload,
    String? mockScenarioOverride,
  }) async {
    _requireMockCustomerUser(token);

    final effectiveScenario = (mockScenarioOverride ?? config.mockScenario)
        ?.trim()
        .toUpperCase();
    final rawItems = payload['items'];
    final itemList = rawItems is List<dynamic> ? rawItems : const <dynamic>[];

    if (effectiveScenario == 'OUTLET_CLOSED') {
      throw ApiException(
        statusCode: 422,
        code: 'OUTLET_CLOSED',
        message:
            'Outlet tutup. Pemesanan hanya diterima pukul 07.00–17.00 WIB.',
        details: <String, dynamic>{
          'server_time': _currentWibIso(),
          'open_time': '07:00:00',
          'close_time': '17:00:00',
        },
      );
    }

    if (effectiveScenario == 'MENU_UNAVAILABLE') {
      final firstMenuId =
          itemList
              .whereType<Map<String, dynamic>>()
              .map((entry) => (entry['menu_id'] as num?)?.toInt())
              .whereType<int>()
              .firstOrNull ??
          10;
      final matchedMenu = _mockMenus
          .where((menu) => menu.id == firstMenuId)
          .firstOrNull;
      throw ApiException(
        statusCode: 422,
        code: 'MENU_UNAVAILABLE',
        message: 'Sebagian menu pada pesanan Anda sedang habis di outlet ini.',
        details: <String, dynamic>{
          'unavailable_menus': <Map<String, dynamic>>[
            <String, dynamic>{
              'menu_id': firstMenuId,
              'name': matchedMenu?.name ?? 'Butter Croissant',
            },
          ],
        },
      );
    }

    if (effectiveScenario == 'MAX_QUANTITY_EXCEEDED') {
      final firstMenuId =
          itemList
              .whereType<Map<String, dynamic>>()
              .map((entry) => (entry['menu_id'] as num?)?.toInt())
              .whereType<int>()
              .firstOrNull ??
          1;
      throw ApiException(
        statusCode: 422,
        code: 'MAX_QUANTITY_EXCEEDED',
        message: 'Maksimal 5 porsi per menu dalam satu pesanan.',
        details: <String, dynamic>{
          'violations': <Map<String, dynamic>>[
            <String, dynamic>{
              'menu_id': firstMenuId,
              'requested_quantity': 6,
              'max_allowed': 5,
            },
          ],
        },
      );
    }

    final activeOrderCount = _mockOrders
        .where((order) => order.status.isActive)
        .length;
    if (activeOrderCount >= 3) {
      throw const ApiException(
        statusCode: 422,
        code: 'ACTIVE_ORDER_LIMIT_REACHED',
        message:
            'Anda masih memiliki 3 pesanan aktif. Selesaikan pesanan sebelumnya terlebih dahulu.',
      );
    }

    final rawOutletId = (payload['outlet_id'] as num?)?.toInt();
    if (rawOutletId == null) {
      throw const ApiException(
        statusCode: 422,
        code: 'VALIDATION_ERROR',
        message: 'outlet_id wajib diisi.',
        details: <String, dynamic>{
          'fields': <String, String>{'outlet_id': 'outlet_id wajib diisi.'},
        },
      );
    }

    final baseOutlet = _mockOutlets
        .where((outlet) => outlet.id == rawOutletId)
        .firstOrNull;
    if (baseOutlet == null) {
      throw const ApiException(
        statusCode: 404,
        code: 'RESOURCE_NOT_FOUND',
        message: 'Outlet tidak ditemukan',
      );
    }

    final isOutletOpen =
        _mockOutletOpenOverrides[rawOutletId] ?? baseOutlet.isOpenNow;
    if (!isOutletOpen) {
      throw ApiException(
        statusCode: 422,
        code: 'OUTLET_CLOSED',
        message:
            'Outlet tutup. Pemesanan hanya diterima pukul 07.00–17.00 WIB.',
        details: <String, dynamic>{
          'server_time': _currentWibIso(),
          'open_time': baseOutlet.openTime,
          'close_time': baseOutlet.closeTime,
        },
      );
    }

    if (itemList.isEmpty) {
      throw const ApiException(
        statusCode: 422,
        code: 'VALIDATION_ERROR',
        message: 'Pesanan minimal berisi 1 menu.',
        details: <String, dynamic>{
          'fields': <String, String>{
            'items': 'items wajib berupa array dan tidak boleh kosong.',
          },
        },
      );
    }

    final qtyByMenu = <int, int>{};
    for (final rawEntry in itemList) {
      if (rawEntry is! Map<String, dynamic>) {
        throw const ApiException(
          statusCode: 422,
          code: 'VALIDATION_ERROR',
          message: 'Format item pesanan tidak valid.',
        );
      }
      final menuId = (rawEntry['menu_id'] as num?)?.toInt();
      final quantity = (rawEntry['quantity'] as num?)?.toInt();
      if (menuId == null || menuId < 1 || quantity == null) {
        throw const ApiException(
          statusCode: 422,
          code: 'VALIDATION_ERROR',
          message: 'menu_id dan quantity wajib berupa angka valid.',
        );
      }
      qtyByMenu[menuId] = (qtyByMenu[menuId] ?? 0) + quantity;
    }

    final violations = <Map<String, dynamic>>[];
    for (final entry in qtyByMenu.entries) {
      if (entry.value < 1 || entry.value > 5) {
        violations.add(<String, dynamic>{
          'menu_id': entry.key,
          'requested_quantity': entry.value,
          'max_allowed': 5,
        });
      }
    }
    if (violations.isNotEmpty) {
      throw ApiException(
        statusCode: 422,
        code: 'MAX_QUANTITY_EXCEEDED',
        message: 'Maksimal 5 porsi per menu dalam satu pesanan.',
        details: <String, dynamic>{'violations': violations},
      );
    }

    final unavailableMenus = <Map<String, dynamic>>[];
    final orderItems = <OrderItemModel>[];
    var totalAmount = 0;

    for (final entry in qtyByMenu.entries) {
      final menuId = entry.key;
      final quantity = entry.value;
      final seed = _mockMenus.where((menu) => menu.id == menuId).firstOrNull;
      if (seed == null ||
          _mockUnavailableKeys.contains('${rawOutletId}_$menuId')) {
        unavailableMenus.add(<String, dynamic>{
          'menu_id': menuId,
          'name': seed?.name ?? 'Menu #$menuId',
        });
        continue;
      }

      final subtotal = seed.basePrice * quantity;
      totalAmount += subtotal;
      orderItems.add(
        OrderItemModel(
          menuId: seed.id,
          menuNameSnapshot: seed.name,
          unitPriceSnapshot: seed.basePrice,
          quantity: quantity,
          subtotal: subtotal,
        ),
      );
    }

    if (unavailableMenus.isNotEmpty) {
      throw ApiException(
        statusCode: 422,
        code: 'MENU_UNAVAILABLE',
        message: 'Sebagian menu pada pesanan Anda sedang habis di outlet ini.',
        details: <String, dynamic>{'unavailable_menus': unavailableMenus},
      );
    }

    final pickupDate = _currentWibDate();
    final pickupCode = _generateUniqueMockPickupCode(pickupDate);
    final rawNote = (payload['customer_note'] as String?)?.trim();
    final createdAt = _currentWibIso();

    final order = OrderModel(
      id: _nextMockOrderId++,
      outletId: baseOutlet.id,
      outlet: OrderOutletSummary(
        id: baseOutlet.id,
        code: baseOutlet.code,
        name: baseOutlet.name,
        locationDetail: baseOutlet.locationDetail,
      ),
      pickupCode: pickupCode,
      pickupDate: pickupDate,
      status: OrderStatus.menunggu,
      totalAmount: totalAmount,
      customerNote: (rawNote == null || rawNote.isEmpty) ? null : rawNote,
      createdAt: createdAt,
      items: List<OrderItemModel>.unmodifiable(orderItems),
    );
    _mockOrders.add(order);

    return ApiResponse<OrderModel>(
      success: true,
      message: 'Pesanan berhasil dibuat',
      rawServerTime: createdAt,
      data: order,
    );
  }

  Future<ApiResponse<OrderModel>> _mockGetOrderDetail({
    required String token,
    required int orderId,
  }) async {
    _requireMockCustomerUser(token);
    final match =
      _mockOrders.where((order) => order.id == orderId).firstOrNull;
    if (match == null) {
      throw const ApiException(
        statusCode: 404,
        code: 'RESOURCE_NOT_FOUND',
        message: 'Pesanan tidak ditemukan',
      );
    }

    return ApiResponse<OrderModel>(
      success: true,
      message: 'Detail pesanan berhasil dimuat',
      rawServerTime: _currentWibIso(),
      data: match,
    );
  }

  Future<ApiResponse<OrderModel>> _mockCancelOrder({
    required String token,
    required int orderId,
    required String cancelReason,
    String? mockScenarioOverride,
  }) async {
    _requireMockCustomerUser(token);

    final effectiveScenario =
        (mockScenarioOverride ?? config.mockScenario)?.trim().toUpperCase();
    if (effectiveScenario == 'ORDER_CANNOT_BE_CANCELLED') {
      final idx = _mockOrders.indexWhere((order) => order.id == orderId);
      if (idx != -1 && _mockOrders[idx].status == OrderStatus.menunggu) {
        _mockOrders[idx] = _mockOrders[idx].copyWith(
          status: OrderStatus.diproses,
        );
      }
      throw const ApiException(
        statusCode: 422,
        code: 'ORDER_CANNOT_BE_CANCELLED',
        message: 'Pesanan sudah DIPROSES oleh barista dan tidak dapat dibatalkan.',
        details: <String, dynamic>{
          'current_status': 'DIPROSES',
          'allowed_status_for_cancel': 'MENUNGGU',
        },
      );
    }

    final index = _mockOrders.indexWhere((order) => order.id == orderId);
    if (index == -1) {
      throw const ApiException(
        statusCode: 404,
        code: 'RESOURCE_NOT_FOUND',
        message: 'Pesanan tidak ditemukan.',
      );
    }

    final trimmedReason = cancelReason.trim();
    if (trimmedReason.length < 5 || trimmedReason.length > 255) {
      throw const ApiException(
        statusCode: 422,
        code: 'VALIDATION_ERROR',
        message: 'Alasan pembatalan wajib diisi minimal 5 karakter (maks. 255).',
        details: <String, dynamic>{
          'cancel_reason': <String>[
            'Alasan pembatalan wajib diisi minimal 5 karakter.',
          ],
        },
      );
    }

    final existing = _mockOrders[index];
    if (existing.status != OrderStatus.menunggu) {
      throw ApiException(
        statusCode: 422,
        code: 'ORDER_CANNOT_BE_CANCELLED',
        message:
            "Pesanan tidak dapat dibatalkan karena status saat ini sudah '${existing.status.apiValue}'.",
        details: <String, dynamic>{
          'current_status': existing.status.apiValue,
          'allowed_status_for_cancel': 'MENUNGGU',
        },
      );
    }

    final cancelledAt = _currentWibIso();
    final updated = existing.copyWith(
      status: OrderStatus.dibatalkan,
      cancelReason: trimmedReason,
      cancelledAt: cancelledAt,
    );
    _mockOrders[index] = updated;

    return ApiResponse<OrderModel>(
      success: true,
      message: 'Pesanan berhasil dibatalkan',
      rawServerTime: cancelledAt,
      data: updated,
    );
  }
  

  Future<ApiResponse<ForgotPasswordData>> _mockForgotPassword({
    required String email,
    String? mockScenarioOverride,
  }) async {
    final normalizedEmail = email.trim().toLowerCase();
    if (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(normalizedEmail)) {
      throw const ApiException(
        statusCode: 422,
        code: 'VALIDATION_ERROR',
        message: 'Email wajib diisi dengan format yang valid.',
        details: <String, dynamic>{
          'email': 'Email wajib diisi dengan format yang valid.',
        },
      );
    }

    final scenario = (mockScenarioOverride ?? config.mockScenario)
        ?.trim()
        .toUpperCase();
    if (scenario == 'TOO_MANY_REQUESTS') {
      throw const ApiException(
        statusCode: 429,
        code: 'TOO_MANY_REQUESTS',
        message: 'Terlalu banyak percobaan. Coba lagi dalam 45 detik.',
        details: <String, dynamic>{'retry_after_seconds': 45},
        retryAfterSeconds: 45,
      );
    }

    final matched = _mockUsers
        .where((record) => record.user.email.toLowerCase() == normalizedEmail)
        .firstOrNull;
    if (matched != null) {
      final otpCode = (100000 + _random.nextInt(900000)).toString();
      _mockOtps[normalizedEmail] = _MockOtpRecord(
        code: otpCode,
        expiresAt: _nowProvider().add(const Duration(minutes: 10)),
        attempts: 0,
      );
    }

    return ApiResponse<ForgotPasswordData>(
      success: true,
      message: 'Jika email terdaftar, kode OTP telah dikirim.',
      rawServerTime: _currentWibIso(),
      data: const ForgotPasswordData(expiresIn: 600, resendAfter: 60),
    );
  }

  Future<ApiResponse<void>> _mockResetPassword({
    required String email,
    required String otp,
    required String password,
    required String passwordConfirmation,
    String? mockScenarioOverride,
  }) async {
    final normalizedEmail = email.trim().toLowerCase();
    final trimmedOtp = otp.trim();
    final fields = <String, String>{};
    if (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(normalizedEmail)) {
      fields['email'] = 'Email wajib diisi dengan format yang valid.';
    }
    if (!RegExp(r'^\d{6}$').hasMatch(trimmedOtp)) {
      fields['otp'] = 'OTP wajib berupa 6 digit angka.';
    }
    if (password.length < 8) {
      fields['password'] = 'Password minimal 8 karakter.';
    } else if (password != passwordConfirmation) {
      fields['password'] = 'Konfirmasi password tidak cocok.';
    }
    if (fields.isNotEmpty) {
      throw ApiException(
        statusCode: 422,
        code: 'VALIDATION_ERROR',
        message: 'Data reset password belum valid.',
        details: fields,
      );
    }

    final scenario = (mockScenarioOverride ?? config.mockScenario)
        ?.trim()
        .toUpperCase();
    if (scenario == 'TOO_MANY_REQUESTS') {
      throw const ApiException(
        statusCode: 429,
        code: 'TOO_MANY_REQUESTS',
        message: 'Terlalu banyak percobaan. Coba lagi dalam 45 detik.',
        details: <String, dynamic>{'retry_after_seconds': 45},
        retryAfterSeconds: 45,
      );
    }
    if (scenario == 'OTP_INVALID') {
      throw const ApiException(
        statusCode: 422,
        code: 'OTP_INVALID',
        message:
            'Kode OTP salah, atau tidak ada OTP aktif untuk email tersebut.',
      );
    }

    final record = _mockOtps[normalizedEmail];
    if (record == null) {
      throw const ApiException(
        statusCode: 422,
        code: 'OTP_INVALID',
        message:
            'Kode OTP salah, atau tidak ada OTP aktif untuk email tersebut.',
      );
    }
    if (record.attempts >= 5) {
      _mockOtps.remove(normalizedEmail);
      throw const ApiException(
        statusCode: 422,
        code: 'OTP_ATTEMPTS_EXCEEDED',
        message: 'Kode OTP salah 5 kali. Minta kode baru.',
      );
    }
    if (_nowProvider().isAfter(record.expiresAt)) {
      _mockOtps.remove(normalizedEmail);
      throw const ApiException(
        statusCode: 422,
        code: 'OTP_EXPIRED',
        message: 'Kode OTP sudah kedaluwarsa. Minta kode baru.',
      );
    }
    if (record.code != trimmedOtp) {
      final nextAttempts = record.attempts + 1;
      if (nextAttempts >= 5) {
        _mockOtps.remove(normalizedEmail);
        throw const ApiException(
          statusCode: 422,
          code: 'OTP_ATTEMPTS_EXCEEDED',
          message: 'Kode OTP salah 5 kali. Minta kode baru.',
        );
      }
      _mockOtps[normalizedEmail] = record.copyWith(attempts: nextAttempts);
      throw ApiException(
        statusCode: 422,
        code: 'OTP_INVALID',
        message: 'Kode OTP salah.',
        details: <String, dynamic>{'remaining_attempts': 5 - nextAttempts},
      );
    }

    final userIndex = _mockUsers.indexWhere(
      (entry) => entry.user.email.toLowerCase() == normalizedEmail,
    );
    if (userIndex == -1) {
      _mockOtps.remove(normalizedEmail);
      throw const ApiException(
        statusCode: 422,
        code: 'OTP_INVALID',
        message:
            'Kode OTP salah, atau tidak ada OTP aktif untuk email tersebut.',
      );
    }

    final userId = _mockUsers[userIndex].user.id;
    _mockUsers[userIndex] = _mockUsers[userIndex].copyWith(password: password);
    _mockTokens.removeWhere((_, id) => id == userId);
    _mockDeviceTokens.removeWhere((_, entry) => entry.userId == userId);
    _mockOtps.remove(normalizedEmail);

    return ApiResponse<void>(
      success: true,
      message: 'Password berhasil direset. Silakan login ulang.',
      rawServerTime: _currentWibIso(),
      data: null,
    );
  }

  Future<ApiResponse<UserModel>> _mockUpdateProfile({
    required String token,
    required String name,
    required String email,
    required String phoneNumber,
  }) async {
    final current = _requireMockCustomerUser(token);
    final userIndex = _mockUsers.indexWhere((u) => u.user.id == current.id);
    final trimmedName = name.trim();
    final normalizedEmail = email.trim().toLowerCase();
    final cleanedPhone = phoneNumber.trim().replaceAll(RegExp(r'[\s\-]'), '');

    final fields = <String, String>{};
    if (trimmedName.isEmpty) {
      fields['name'] = 'Nama wajib diisi.';
    } else if (trimmedName.length > 100) {
      fields['name'] = 'Nama maksimal 100 karakter.';
    }
    if (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(normalizedEmail)) {
      fields['email'] = 'Email wajib diisi dengan format yang valid.';
    } else {
      final duplicate = _mockUsers.any(
        (u) =>
            u.user.id != current.id &&
            u.user.email.toLowerCase() == normalizedEmail,
      );
      if (duplicate) {
        fields['email'] = 'Email sudah dipakai akun lain.';
      }
    }
    if (cleanedPhone.isEmpty) {
      fields['phone_number'] = 'Nomor HP wajib diisi untuk pelanggan.';
    } else if (!RegExp(r'^(?:\+62|62|0)8[1-9][0-9]{6,11}$')
        .hasMatch(cleanedPhone)) {
      fields['phone_number'] =
          'Format nomor HP tidak valid (contoh: 081234567890).';
    }
    if (fields.isNotEmpty) {
      throw ApiException(
        statusCode: 422,
        code: 'VALIDATION_ERROR',
        message: 'Perubahan profil belum valid.',
        details: fields,
      );
    }

    final updated = _mockUsers[userIndex].user.copyWith(
          name: trimmedName,
          email: normalizedEmail,
          phoneNumber: cleanedPhone,
        );
    _mockUsers[userIndex] = _mockUsers[userIndex].copyWith(user: updated);

    return ApiResponse<UserModel>(
      success: true,
      message: 'Profil berhasil diperbarui',
      rawServerTime: _currentWibIso(),
      data: updated,
    );
  }

  Future<ApiResponse<UserModel>> _mockUploadProfilePhoto({
    required String token,
    required Uint8List bytes,
    required String filename,
    String? mockScenarioOverride,
  }) async {
    final current = _requireMockCustomerUser(token);
    final userIndex = _mockUsers.indexWhere((u) => u.user.id == current.id);
    final scenario = (mockScenarioOverride ?? config.mockScenario)
        ?.trim()
        .toUpperCase();
    if (scenario == 'TOO_MANY_REQUESTS') {
      throw const ApiException(
        statusCode: 429,
        code: 'TOO_MANY_REQUESTS',
        message: 'Terlalu banyak percobaan. Coba lagi dalam 45 detik.',
        details: <String, dynamic>{'retry_after_seconds': 45},
        retryAfterSeconds: 45,
      );
    }
    final ext = filename.split('.').last.toLowerCase();
    if (!const <String>{'jpg', 'jpeg', 'png', 'webp'}.contains(ext)) {
      throw const ApiException(
        statusCode: 422,
        code: 'VALIDATION_ERROR',
        message: 'Format harus jpg, jpeg, png, atau webp.',
        details: <String, dynamic>{
          'photo': 'Format harus jpg, jpeg, png, atau webp.',
        },
      );
    }
    if (bytes.length > 2 * 1024 * 1024) {
      throw const ApiException(
        statusCode: 422,
        code: 'VALIDATION_ERROR',
        message: 'Ukuran maksimal 2 MB.',
        details: <String, dynamic>{'photo': 'Ukuran maksimal 2 MB.'},
      );
    }

    final updated = _mockUsers[userIndex].user.copyWith(
          profilePhotoUrl:
              'https://placehold.co/400x400/png?text=${Uri.encodeComponent(current.name)}',
        );
    _mockUsers[userIndex] = _mockUsers[userIndex].copyWith(user: updated);

    return ApiResponse<UserModel>(
      success: true,
      message: 'Foto profil berhasil diperbarui',
      rawServerTime: _currentWibIso(),
      data: updated,
    );
  }

  Future<ApiResponse<UserModel>> _mockDeleteProfilePhoto(String token) async {
    final current = _requireMockCustomerUser(token);
    final userIndex = _mockUsers.indexWhere((u) => u.user.id == current.id);
    final updated = _mockUsers[userIndex].user.copyWith(
          clearProfilePhotoUrl: true,
        );
    _mockUsers[userIndex] = _mockUsers[userIndex].copyWith(user: updated);

    return ApiResponse<UserModel>(
      success: true,
      message: 'Foto profil berhasil dihapus',
      rawServerTime: _currentWibIso(),
      data: updated,
    );
  }

  Future<ApiResponse<void>> _mockChangePassword({
    required String token,
    required String currentPassword,
    required String password,
    required String passwordConfirmation,
    String? mockScenarioOverride,
  }) async {
    final current = _requireMockCustomerUser(token);
    final userIndex = _mockUsers.indexWhere((u) => u.user.id == current.id);
    final scenario = (mockScenarioOverride ?? config.mockScenario)
        ?.trim()
        .toUpperCase();
    if (scenario == 'TOO_MANY_REQUESTS') {
      throw const ApiException(
        statusCode: 429,
        code: 'TOO_MANY_REQUESTS',
        message: 'Terlalu banyak percobaan. Coba lagi dalam 45 detik.',
        details: <String, dynamic>{'retry_after_seconds': 45},
        retryAfterSeconds: 45,
      );
    }

    final fields = <String, String>{};
    if (currentPassword.isEmpty) {
      fields['current_password'] = 'Password lama wajib diisi.';
    }
    if (password.length < 8) {
      fields['password'] = 'Password minimal 8 karakter.';
    } else if (password != passwordConfirmation) {
      fields['password'] = 'Konfirmasi password tidak cocok.';
    } else if (password == currentPassword) {
      fields['password'] = 'Password baru harus berbeda dari password lama.';
    }
    if (fields.isNotEmpty) {
      throw ApiException(
        statusCode: 422,
        code: 'VALIDATION_ERROR',
        message: 'Perubahan password belum valid.',
        details: fields,
      );
    }

    if (_mockUsers[userIndex].password != currentPassword) {
      throw const ApiException(
        statusCode: 422,
        code: 'CURRENT_PASSWORD_INVALID',
        message: 'Password lama salah.',
      );
    }

    _mockUsers[userIndex] = _mockUsers[userIndex].copyWith(password: password);
    // Revoke all other tokens while keeping the current active token valid.
    _mockTokens.removeWhere((key, id) => id == current.id && key != token);

    return ApiResponse<void>(
      success: true,
      message: 'Password berhasil diperbarui',
      rawServerTime: _currentWibIso(),
      data: null,
    );
  }

  Future<ApiResponse<DeviceTokenModel>> _mockRegisterDeviceToken({
    required String token,
    required String deviceToken,
    required String platform,
  }) async {
    final current = _requireMockCustomerUser(token);
    final fields = <String, String>{};
    if (deviceToken.isEmpty) {
      fields['token'] = 'Token perangkat wajib diisi.';
    } else if (deviceToken.length < 10) {
      fields['token'] = 'Token perangkat minimal 10 karakter.';
    } else if (deviceToken.length > 255) {
      fields['token'] = 'Token perangkat maksimal 255 karakter.';
    }
    if (platform.isEmpty) {
      fields['platform'] = 'Platform wajib dipilih.';
    } else if (platform != 'android' && platform != 'ios') {
      fields['platform'] = 'Platform harus android atau ios.';
    }
    if (fields.isNotEmpty) {
      throw ApiException(
        statusCode: 422,
        code: 'VALIDATION_ERROR',
        message: 'Data device token tidak valid.',
        details: fields,
      );
    }

    final nowIso = _currentWibIso();
    final existing = _mockDeviceTokens[deviceToken];
    final record = _MockDeviceTokenRecord(
      id: existing?.id ?? _nextMockDeviceTokenId++,
      userId: current.id,
      token: deviceToken,
      platform: platform,
      lastUsedAt: nowIso,
    );
    _mockDeviceTokens[deviceToken] = record;

    return ApiResponse<DeviceTokenModel>(
      success: true,
      message: 'Device token berhasil didaftarkan',
      rawServerTime: nowIso,
      data: DeviceTokenModel(
        id: record.id,
        platform: record.platform,
        lastUsedAt: record.lastUsedAt,
      ),
    );
  }

  Future<ApiResponse<void>> _mockUnregisterDeviceToken({
    required String token,
    required String deviceToken,
  }) async {
    final current = _requireMockCustomerUser(token);
    if (deviceToken.length < 10 || deviceToken.length > 255) {
      throw const ApiException(
        statusCode: 422,
        code: 'VALIDATION_ERROR',
        message: 'Token perangkat harus terdiri dari 10 hingga 255 karakter.',
        details: <String, String>{
          'token': 'Token perangkat harus terdiri dari 10 hingga 255 karakter.',
        },
      );
    }

    final existing = _mockDeviceTokens[deviceToken];
    if (existing != null && existing.userId == current.id) {
      _mockDeviceTokens.remove(deviceToken);
    }

    return ApiResponse<void>(
      success: true,
      message: 'Device token berhasil dihapus',
      rawServerTime: _currentWibIso(),
      data: null,
    );
  }

  String _generateUniqueMockPickupCode(String pickupDate) {
    final usedToday = _mockOrders
        .where((order) => order.pickupDate == pickupDate)
        .map((order) => order.pickupCode)
        .toSet();

    for (var attempt = 0; attempt < 10; attempt++) {
      final buffer = StringBuffer();
      for (var i = 0; i < 6; i++) {
        buffer.write(
          _pickupCodeAlphabet[_random.nextInt(_pickupCodeAlphabet.length)],
        );
      }
      final candidate = buffer.toString();
      if (!usedToday.contains(candidate)) {
        return candidate;
      }
    }

    throw const ApiException(
      statusCode: 500,
      code: 'PICKUP_CODE_GENERATION_FAILED',
      message: 'Gagal menghasilkan kode pengambilan unik. Silakan coba lagi.',
    );
  }

  String _currentWibDate() {
    final wib = _nowProvider().toUtc().add(const Duration(hours: 7));
    String twoDigits(int n) => n.toString().padLeft(2, '0');
    return '${wib.year}-${twoDigits(wib.month)}-${twoDigits(wib.day)}';
  }

  String _currentWibIso() {
    final wib = _nowProvider().toUtc().add(const Duration(hours: 7));
    String twoDigits(int n) => n.toString().padLeft(2, '0');
    return '${wib.year}-${twoDigits(wib.month)}-${twoDigits(wib.day)}'
        'T${twoDigits(wib.hour)}:${twoDigits(wib.minute)}:${twoDigits(wib.second)}+07:00';
  }
}
