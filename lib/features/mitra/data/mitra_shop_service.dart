import 'dart:convert';

import '../../../core/network/api_client.dart';
import '../../../shared/format_labels.dart';
import '../../auth/services/auth_service.dart';
import '../../waste_reward/data/reward_service.dart'
    show OwnedRewardVoucher, rewardWholesaleMinItems;

class ShopProduct {
  const ShopProduct({
    required this.id,
    required this.name,
    this.category = '',
    required this.description,
    required this.imageUrl,
    required this.price,
    this.priceB2c,
    this.priceB2b,
    this.favoriteCount = 0,
    this.isFavorited = false,
    this.soldCount = 0,
    this.averageRating = 0,
    this.ratingCount = 0,
    required this.stock,
    required this.weightGrams,
  });
  final int id;
  final String name;
  final String category;
  final String description;
  final String? imageUrl;
  final int price;

  /// Prices set by Admin. Null means the API did not return that price.
  final int? priceB2c;
  final int? priceB2b;
  final int favoriteCount;
  final bool isFavorited;
  final int soldCount;
  final double averageRating;
  final int ratingCount;
  final int stock;
  final int weightGrams;

  ShopProduct copyWith({int? favoriteCount, bool? isFavorited}) => ShopProduct(
    id: id,
    name: name,
    category: category,
    description: description,
    imageUrl: imageUrl,
    price: price,
    priceB2c: priceB2c,
    priceB2b: priceB2b,
    favoriteCount: favoriteCount ?? this.favoriteCount,
    isFavorited: isFavorited ?? this.isFavorited,
    soldCount: soldCount,
    averageRating: averageRating,
    ratingCount: ratingCount,
    stock: stock,
    weightGrams: weightGrams,
  );

  factory ShopProduct.fromJson(
    Map<String, dynamic> json,
    String baseUrl,
  ) => ShopProduct(
    id: _integer(json['id']),
    name: '${json['name'] ?? ''}',
    category: '${json['category'] ?? ''}',
    description: '${json['description'] ?? ''}',
    imageUrl: _absoluteUrl(json['image_url'] as String?, baseUrl),
    price: _integer(json['price']),
    priceB2c: json['price_b2c'] == null ? null : _integer(json['price_b2c']),
    priceB2b: json['price_b2b'] == null ? null : _integer(json['price_b2b']),
    favoriteCount: _integer(json['favorite_count']),
    isFavorited: json['is_favorited'] == true,
    soldCount: _integer(json['sold_count']),
    averageRating: (json['average_rating'] as num?)?.toDouble() ?? 0,
    ratingCount: _integer(json['rating_count']),
    stock: _integer(json['stock']),
    weightGrams: _integer(json['weight_grams']),
  );
}

class ShopCartLine {
  const ShopCartLine({
    required this.id,
    required this.name,
    required this.description,
    required this.imageUrl,
    required this.unitPrice,
    required this.quantity,
    required this.lineTotal,
    required this.stock,
    required this.weightGrams,
  });
  final int id;
  final String name;
  final String description;
  final String? imageUrl;
  final int unitPrice;
  final int quantity;
  final int lineTotal;
  final int stock;
  final int weightGrams;
  factory ShopCartLine.fromJson(Map<String, dynamic> json, String baseUrl) =>
      ShopCartLine(
        id: _integer(json['id']),
        name: '${json['name'] ?? ''}',
        description: '${json['description'] ?? ''}',
        imageUrl: _absoluteUrl(json['image_url'] as String?, baseUrl),
        unitPrice: _integer(json['unit_price']),
        quantity: _integer(json['quantity']),
        lineTotal: _integer(json['line_total']),
        stock: _integer(json['stock']),
        weightGrams: _integer(json['weight_grams']),
      );
}

class ShopCart {
  const ShopCart({
    required this.items,
    required this.count,
    required this.subtotal,
    required this.weightGrams,
  });
  final List<ShopCartLine> items;
  final int count;
  final int subtotal;
  final int weightGrams;
}

class ShopDestination {
  const ShopDestination({required this.id, required this.label});
  final String id;
  final String label;
  factory ShopDestination.fromJson(Map<String, dynamic> json) =>
      ShopDestination(
        id: '${json['id'] ?? ''}',
        label: '${json['label'] ?? ''}',
      );
}

class ShopShippingOption {
  const ShopShippingOption({
    required this.courierCode,
    required this.courierName,
    required this.service,
    required this.description,
    required this.eta,
    required this.cost,
  });
  final String courierCode;
  final String courierName;
  final String service;
  final String description;
  final String eta;
  final int cost;
  factory ShopShippingOption.fromJson(Map<String, dynamic> json) =>
      ShopShippingOption(
        courierCode: '${json['courier_code'] ?? ''}',
        courierName: '${json['courier_name'] ?? ''}',
        service: '${json['service'] ?? ''}',
        // Sebagian ekspedisi hanya mengirim kode angka, misalnya '240'.
        description: '${json['description'] ?? ''}'.replaceFirst(
          RegExp(r'^\s*\d+\s*$'),
          '',
        ),
        eta: shippingEtaLabel('${json['etd'] ?? ''}'),
        cost: _integer(json['cost']),
      );
}

class ShopOrderItem {
  const ShopOrderItem({
    required this.name,
    required this.quantity,
    required this.unitPrice,
  });
  final String name;
  final int quantity;
  final int unitPrice;
}

class ShopTrackingEvent {
  const ShopTrackingEvent({
    required this.description,
    required this.date,
    required this.time,
    required this.location,
  });

  final String description;
  final String date;
  final String time;
  final String location;

  factory ShopTrackingEvent.fromJson(Map<String, dynamic> json) =>
      ShopTrackingEvent(
        description: '${json['description'] ?? ''}',
        date: '${json['date'] ?? ''}',
        time: '${json['time'] ?? ''}',
        location: '${json['location'] ?? ''}',
      );
}

class ShopTrackingData {
  const ShopTrackingData({
    required this.status,
    required this.courier,
    required this.awb,
    required this.delivered,
    required this.events,
    this.orderStatus = '',
  });

  final String status;
  final String courier;
  final String awb;
  final bool delivered;
  final List<ShopTrackingEvent> events;
  final String orderStatus;

  factory ShopTrackingData.fromJson(Map<String, dynamic> json) =>
      ShopTrackingData(
        status: '${json['status'] ?? ''}',
        courier: '${json['courier'] ?? ''}',
        awb: '${json['awb'] ?? ''}',
        delivered: json['delivered'] == true,
        orderStatus: '${json['order_status'] ?? ''}',
        events: (json['events'] as List? ?? const [])
            .whereType<Map>()
            .map(
              (item) =>
                  ShopTrackingEvent.fromJson(Map<String, dynamic>.from(item)),
            )
            .toList(growable: false),
      );
}

class ShopOrder {
  const ShopOrder({
    required this.id,
    required this.amount,
    required this.status,
    required this.paymentStatus,
    required this.fulfillmentMethod,
    required this.shippingCost,
    required this.destination,
    required this.shippingAddress,
    this.deliveryLatitude,
    this.deliveryLongitude,
    required this.courierName,
    required this.courierService,
    required this.trackingNumber,
    this.trackingSimulated = false,
    required this.pickupDate,
    required this.createdAt,
    required this.snapUrl,
    this.canSimulatePayment = false,
    required this.items,
    this.reviewRating,
    this.reviewComment = '',
    this.reviewedAt = '',
  });
  final String id;
  final int amount;
  final String status;
  final String paymentStatus;
  final String fulfillmentMethod;
  final int shippingCost;
  final String destination;
  final String shippingAddress;
  final double? deliveryLatitude;
  final double? deliveryLongitude;
  final String courierName;
  final String courierService;
  final String trackingNumber;
  final bool trackingSimulated;
  final String pickupDate;
  final String createdAt;
  final String snapUrl;

  /// Diisi server hanya selama mode demo, untuk pesanan yang belum dibayar.
  final bool canSimulatePayment;
  final List<ShopOrderItem> items;
  final int? reviewRating;
  final String reviewComment;
  final String reviewedAt;

  bool get canCancel => paymentStatus == 'PENDING' && status == 'PENDING';

  bool get canReview =>
      paymentStatus == 'PAID' &&
      (status == 'DELIVERED' || status == 'PICKED_UP') &&
      reviewRating == null;

  factory ShopOrder.fromJson(Map<String, dynamic> json) => ShopOrder(
    id: '${json['order_id'] ?? ''}',
    amount: _integer(json['amount']),
    status: '${json['status_code'] ?? ''}',
    paymentStatus: '${json['payment_status_code'] ?? ''}',
    fulfillmentMethod: '${json['fulfillment_method'] ?? 'courier'}',
    shippingCost: _integer(json['shipping_cost']),
    destination: '${json['destination_label'] ?? ''}',
    shippingAddress: '${json['shipping_address'] ?? ''}',
    deliveryLatitude: double.tryParse('${json['delivery_latitude'] ?? ''}'),
    deliveryLongitude: double.tryParse('${json['delivery_longitude'] ?? ''}'),
    courierName: '${json['courier_name'] ?? ''}',
    courierService: '${json['courier_service'] ?? ''}',
    trackingNumber: '${json['tracking_number'] ?? ''}',
    trackingSimulated: json['tracking_simulated'] == true,
    pickupDate: '${json['pickup_date'] ?? ''}',
    createdAt: '${json['created_at'] ?? ''}',
    snapUrl: '${json['snap_url'] ?? ''}',
    canSimulatePayment: json['can_simulate_payment'] == true,
    reviewRating: json['review_rating'] == null
        ? null
        : _integer(json['review_rating']),
    reviewComment: '${json['review_comment'] ?? ''}',
    reviewedAt: '${json['reviewed_at'] ?? ''}',
    items: (json['products'] as List? ?? const [])
        .whereType<Map>()
        .map(
          (e) => ShopOrderItem(
            name: '${e['name'] ?? ''}',
            quantity: _integer(e['quantity']),
            unitPrice: _integer(e['unit_price']),
          ),
        )
        .toList(growable: false),
  );
}

class ShopCheckoutResult {
  const ShopCheckoutResult({
    required this.orderId,
    required this.orderUrl,
    required this.paymentUrl,
    required this.totalAmount,
    this.alreadyPaid = false,
  });
  final String orderId;
  final String orderUrl;
  final String paymentUrl;
  final int totalAmount;

  /// Tagihan Rp0 karena voucher menutup semuanya, jadi tidak ada halaman bayar.
  final bool alreadyPaid;
}

class ShopVoucherPreview {
  const ShopVoucherPreview({
    required this.title,
    required this.goodsDiscount,
    required this.shippingDiscount,
    required this.subtotal,
    required this.shippingCost,
    required this.totalDue,
  });

  final String title;
  final int goodsDiscount;
  final int shippingDiscount;
  final int subtotal;
  final int shippingCost;
  final int totalDue;

  factory ShopVoucherPreview.fromJson(Map<String, dynamic> json) =>
      ShopVoucherPreview(
        title: '${json['voucher_title'] ?? ''}',
        goodsDiscount: _integer(json['goods_discount']),
        shippingDiscount: _integer(json['shipping_discount']),
        subtotal: _integer(json['subtotal']),
        shippingCost: _integer(json['shipping_cost']),
        totalDue: _integer(json['total_due']),
      );
}

class ConsumerCheckoutVoucher {
  const ConsumerCheckoutVoucher({
    required this.id,
    required this.code,
    required this.title,
    required this.description,
    required this.valueLabel,
    required this.minimumSubtotal,
    required this.isEligible,
    this.kind = 'discount',
  });

  final int id;
  final String code;
  final String title;
  final String description;
  final String valueLabel;
  final int minimumSubtotal;
  final bool isEligible;

  /// `discount`, `shipping`, atau `wholesale`.
  final String kind;

  bool get isShipping => kind == 'shipping';
  bool get isWholesale => kind == 'wholesale';

  factory ConsumerCheckoutVoucher.fromJson(Map<String, dynamic> json) =>
      ConsumerCheckoutVoucher(
        id: _integer(json['id']),
        code: '${json['code'] ?? ''}',
        title: rupiahTextLabel('${json['title'] ?? ''}'),
        description: rupiahTextLabel('${json['description'] ?? ''}'),
        valueLabel: voucherValueLabel('${json['value_label'] ?? ''}'),
        minimumSubtotal: _integer(json['minimum_subtotal']),
        isEligible: json['is_eligible'] == true,
      );
}

class ShopReview {
  const ShopReview({
    required this.id,
    required this.orderId,
    required this.reviewer,
    required this.productNames,
    required this.productIds,
    required this.rating,
    required this.comment,
    required this.createdAt,
  });

  final int id;
  final String orderId;
  final String reviewer;
  final List<String> productNames;
  final List<int> productIds;
  final int rating;
  final String comment;
  final String createdAt;

  factory ShopReview.fromJson(Map<String, dynamic> json) => ShopReview(
    id: _integer(json['id']),
    orderId: '${json['order_id'] ?? ''}',
    reviewer: '${json['reviewer'] ?? 'Konsumen GreenLoop'}',
    productNames: (json['product_names'] as List? ?? const [])
        .map((value) => '$value')
        .toList(growable: false),
    productIds: (json['product_ids'] as List? ?? const [])
        .whereType<num>()
        .map((value) => value.toInt())
        .toList(growable: false),
    rating: _integer(json['rating']),
    comment: '${json['comment'] ?? ''}',
    createdAt: '${json['created_at'] ?? ''}',
  );
}

class MitraShopService {
  MitraShopService(AuthService authService)
    : authService = authService,
      _api = authService.apiClient;

  final AuthService authService;
  final ApiClient _api;
  String get baseUrl => _api.baseUrl;

  Future<List<ShopProduct>> products({
    String search = '',
    String sort = 'popular',
  }) async {
    final path = Uri(
      path: '/katalog/api/products/',
      queryParameters: {
        if (search.trim().isNotEmpty) 'search': search.trim(),
        'sort': sort,
      },
    ).toString();
    final response = await _api.get(path);
    final data = _decode(response);
    return (data['products'] as List? ?? const [])
        .whereType<Map>()
        .map(
          (item) =>
              ShopProduct.fromJson(Map<String, dynamic>.from(item), baseUrl),
        )
        .toList(growable: false);
  }

  Future<Map<String, dynamic>> toggleFavorite(int productId) async =>
      _decode(await _api.post('/katalog/api/products/$productId/favorite/'));

  Future<ShopCart> cart() async {
    final data = _decode(await _api.get('/katalog/api/cart/'));
    return ShopCart(
      items: (data['items'] as List? ?? const [])
          .whereType<Map>()
          .map(
            (item) =>
                ShopCartLine.fromJson(Map<String, dynamic>.from(item), baseUrl),
          )
          .toList(growable: false),
      count: _integer(data['count']),
      subtotal: _integer(data['subtotal']),
      weightGrams: _integer(data['weight_grams']),
    );
  }

  Future<void> add(int productId, {int quantity = 1}) async => _decode(
    await _api.post(
      '/katalog/api/cart/add/',
      body: {'product_id': productId, 'quantity': quantity},
    ),
  );
  Future<void> updateQuantity(int productId, int quantity) async => _decode(
    await _api.post(
      '/katalog/api/cart/$productId/',
      body: {'quantity': quantity},
    ),
  );
  Future<void> remove(int productId) async => _decode(
    await _api.post('/katalog/api/cart/$productId/', body: {'remove': true}),
  );

  Future<List<ShopDestination>> searchDestinations(String query) async {
    final uri = Uri(
      path: '/katalog/api/shipping/destinations/',
      queryParameters: {'q': query},
    );
    final response = await _api.get(uri.toString());
    final data = _decode(response);
    return (data['destinations'] as List? ?? const [])
        .whereType<Map>()
        .map(
          (item) => ShopDestination.fromJson(Map<String, dynamic>.from(item)),
        )
        .toList(growable: false);
  }

  /// Uses the same Django geocoding endpoint as the website checkout map.
  /// Try the selected delivery region first, then the pilot area, then the
  /// original query, matching `findMapLocation` in catalog_checkout.js.
  Future<List<Map<String, dynamic>>> searchMapLocations(
    String query, {
    String region = '',
  }) async {
    final cleanQuery = query.trim();
    if (cleanQuery.length < 3) return const [];
    final cleanRegion = region.trim();
    final candidates = <String>{
      if (cleanRegion.isNotEmpty &&
          cleanRegion.toLowerCase() != cleanQuery.toLowerCase())
        '$cleanQuery, $cleanRegion',
      '$cleanQuery, Depok, Jawa Barat',
      cleanQuery,
    };

    try {
      for (final candidate in candidates) {
        final uri = Uri(
          path: '/katalog/api/shipping/geocode/',
          queryParameters: {'q': candidate},
        );
        final data = _decode(await _api.get(uri.toString()));
        final results = (data['results'] as List? ?? const [])
            .whereType<Map>()
            .map((item) => Map<String, dynamic>.from(item))
            .toList(growable: false);
        if (results.isNotEmpty) return results;
      }
    } on ApiException catch (error) {
      if (error.isLoginRedirect) {
        await authService.checkSession(force: true);
      }
      rethrow;
    }
    return const [];
  }

  /// Resolves a map-derived address from its most specific region toward the
  /// city. Carrier destination databases often do not index neighborhoods,
  /// while the map reverse geocoder includes them in [regionQuery].
  Future<List<ShopDestination>> searchDestinationsForRegion(
    String regionQuery,
  ) async {
    final parts = regionQuery
        .split(',')
        .map((part) => part.trim())
        .where((part) => part.isNotEmpty)
        .toList(growable: false);
    if (parts.length < 2) return searchDestinations(regionQuery);

    for (var start = 0; start < parts.length - 1; start++) {
      final results = await searchDestinations(parts.skip(start).join(', '));
      if (results.isNotEmpty) return results;
    }
    final cityResults = await searchDestinations(parts[parts.length - 2]);
    if (cityResults.isNotEmpty) return cityResults;
    return const [];
  }

  Future<List<ShopShippingOption>> shippingOptions(String destinationId) async {
    final data = _decode(
      await _api.post(
        '/katalog/api/shipping/calculate/',
        body: {'destination_id': destinationId},
      ),
    );
    return (data['options'] as List? ?? const [])
        .whereType<Map>()
        .map(
          (item) =>
              ShopShippingOption.fromJson(Map<String, dynamic>.from(item)),
        )
        .where(
          (option) =>
              const {'jne', 'jnt'}.contains(option.courierCode.toLowerCase()),
        )
        .toList(growable: false);
  }

  /// Returns every courier service available for a destination.
  /// Consumer checkout uses this method; Mitra checkout keeps its JNE/J&T
  /// restriction in [shippingOptions].
  Future<List<ShopShippingOption>> allShippingOptions(
    String destinationId,
  ) async {
    final data = _decode(
      await _api.post(
        '/katalog/api/shipping/calculate/',
        body: {'destination_id': destinationId},
      ),
    );
    return (data['options'] as List? ?? const [])
        .whereType<Map>()
        .map(
          (item) =>
              ShopShippingOption.fromJson(Map<String, dynamic>.from(item)),
        )
        .toList(growable: false);
  }

  Future<ShopCheckoutResult> checkout({
    required String recipient,
    required String phone,
    required String method,
    String address = '',
    String destinationId = '',
    String destinationLabel = '',
    double? deliveryLatitude,
    double? deliveryLongitude,
    ShopShippingOption? shipping,
    DateTime? pickupDate,
    String voucherCode = '',
  }) async {
    final fields = <String, String>{
      'recipient_name': recipient.trim(),
      'phone': phone.trim(),
      'fulfillment_method': method,
    };
    if (voucherCode.trim().isNotEmpty) {
      fields['voucher_code'] = voucherCode.trim().toUpperCase();
    }
    if (method == 'self_pickup') {
      if (pickupDate != null) {
        fields['pickup_date'] =
            '${pickupDate.year.toString().padLeft(4, '0')}-${pickupDate.month.toString().padLeft(2, '0')}-${pickupDate.day.toString().padLeft(2, '0')}';
      }
    } else {
      fields.addAll({
        'shipping_address': address.trim(),
        'destination_id': destinationId,
        'destination_label': destinationLabel,
        'courier_code': shipping?.courierCode ?? '',
        'courier_service': shipping?.service ?? '',
        if (deliveryLatitude != null)
          'delivery_latitude': deliveryLatitude.toStringAsFixed(6),
        if (deliveryLongitude != null)
          'delivery_longitude': deliveryLongitude.toStringAsFixed(6),
      });
    }
    final response = await _api.postForm(
      '/katalog/api/orders/create/',
      fields: fields,
    );
    late final Map<String, dynamic> data;
    try {
      data = _decode(response);
    } on ApiException catch (error) {
      if (error.statusCode >= 500) {
        throw ApiException(
          statusCode: error.statusCode,
          message:
              'Server gagal menyelesaikan checkout (HTTP ${error.statusCode}). Pesanan mungkin sudah tercatat. Cek Riwayat Pesanan sebelum mencoba membayar lagi.',
        );
      }
      rethrow;
    }
    final token = '${data['snap_url'] ?? ''}';
    final alreadyPaid = data['paid'] == true;
    if (!alreadyPaid && (token.isEmpty || token == 'null')) {
      throw ApiException(
        statusCode: 502,
        message: 'Tautan pembayaran dari server belum tersedia. Pesanan mungkin belum dibuat; periksa Riwayat Pesanan sebelum mengulangi checkout.',
      );
    }
    final orderUrl = '${data['order_url'] ?? ''}';
    final orderSegments =
        Uri.tryParse(orderUrl)?.pathSegments
            .where((segment) => segment.isNotEmpty)
            .toList(growable: false) ??
        const <String>[];
    return ShopCheckoutResult(
      orderId:
          '${data['order_id'] ?? (orderSegments.isEmpty ? '' : orderSegments.last)}',
      orderUrl: orderUrl,
      paymentUrl: _absoluteUrl(token, baseUrl) ?? token,
      totalAmount: _integer(data['total_amount']),
      alreadyPaid: alreadyPaid,
    );
  }

  Future<List<ShopOrder>> orders() async {
    final response = await _api
        .get('/katalog/api/orders/')
        .timeout(
          const Duration(seconds: 8),
          onTimeout: () => throw const ApiException(
            statusCode: 0,
            message: 'Riwayat pesanan tidak merespons selama 8 detik. Periksa koneksi internet dan alamat server API, lalu coba muat ulang.',
          ),
        );
    if (response.statusCode < 200 || response.statusCode >= 300) {
      _decode(response);
    }
    final decoded = jsonDecode(response.body);
    final list = decoded is List
        ? decoded
        : decoded is Map
        ? decoded['results'] ?? decoded['orders'] ?? decoded['data']
        : null;
    if (list is! List) {
      throw const ApiException(
        statusCode: 0,
        message: 'Format data riwayat pesanan dari server tidak dikenali. Coba muat ulang atau periksa endpoint API.',
      );
    }
    return list
        .whereType<Map>()
        .map((e) => ShopOrder.fromJson(Map<String, dynamic>.from(e)))
        .toList(growable: false);
  }

  Future<ShopTrackingData> trackOrder(String orderId) async {
    final response = await _api.get('/katalog/api/orders/$orderId/tracking/');
    final data = _decode(response);
    return ShopTrackingData.fromJson(data);
  }

  Future<List<ShopReview>> publicReviews({int? productId}) async {
    final path = productId == null
        ? '/katalog/api/reviews/'
        : '/katalog/api/reviews/?product_id=$productId';
    final data = _decode(await _api.get(path));
    return (data['reviews'] as List? ?? const [])
        .whereType<Map>()
        .map((item) => ShopReview.fromJson(Map<String, dynamic>.from(item)))
        .toList(growable: false);
  }

  Future<ShopVoucherPreview> previewRewardVoucher({
    required String code,
    required int subtotal,
    required int shippingCost,
    required bool wholesaleOrder,
  }) async {
    final response = await _api.post(
      '/api/rewards/preview/',
      body: {
        'voucher_code': code.trim().toUpperCase(),
        'subtotal': subtotal,
        'shipping_cost': shippingCost,
        'wholesale_order': wholesaleOrder,
      },
    );
    return ShopVoucherPreview.fromJson(_decode(response));
  }

  /// Voucher hasil tukar poin milik Mitra yang belum dipakai dan belum
  /// kedaluwarsa. Potongannya tetap dihitung server lewat
  /// [previewRewardVoucher].
  Future<List<ConsumerCheckoutVoucher>> mitraCheckoutVouchers({
    required int subtotal,
    required int itemCount,
  }) async {
    final data = _decode(await _api.get('/api/rewards/'));
    return (data['owned_vouchers'] as List? ?? const [])
        .whereType<Map<String, dynamic>>()
        .map(OwnedRewardVoucher.fromJson)
        .where((voucher) => voucher.available && voucher.code.isNotEmpty)
        .map(
          (voucher) => ConsumerCheckoutVoucher(
            id: voucher.id,
            code: voucher.code,
            title: voucher.title,
            description: voucher.code,
            valueLabel: voucher.valueLabel,
            minimumSubtotal: voucher.minimumSubtotal,
            kind: voucher.kind,
            isEligible:
                subtotal >= voucher.minimumSubtotal &&
                (voucher.kind != 'wholesale' ||
                    itemCount >= rewardWholesaleMinItems),
          ),
        )
        .toList(growable: false);
  }

  Future<List<ConsumerCheckoutVoucher>> consumerCheckoutVouchers({
    required int subtotal,
  }) async {
    final path = Uri(
      path: '/api/rewards/consumer-vouchers/',
      queryParameters: {'subtotal': '$subtotal'},
    ).toString();
    final data = _decode(await _api.get(path));
    return (data['results'] as List? ?? const [])
        .whereType<Map>()
        .map(
          (row) =>
              ConsumerCheckoutVoucher.fromJson(Map<String, dynamic>.from(row)),
        )
        .toList(growable: false);
  }

  Future<ShopReview> submitReview(
    String orderId, {
    required int rating,
    required String comment,
  }) async {
    final data = _decode(
      await _api.post(
        '/katalog/api/orders/$orderId/review/',
        body: {'rating': rating, 'comment': comment.trim()},
      ),
    );
    return ShopReview.fromJson(
      Map<String, dynamic>.from(data['review'] as Map),
    );
  }

  Future<void> refreshPayment(String orderId) async => _decode(
    await _api.post(
      '/katalog/api/orders/$orderId/refresh-payment/',
      body: const {},
    ),
  );

  /// Mode demo: menandai pesanan lunas tanpa membuka Midtrans.
  Future<void> simulatePayment(String orderId) async => _decode(
    await _api.post(
      '/katalog/api/orders/$orderId/simulate-payment/',
      body: const {},
    ),
  );

  /// Membatalkan pesanan yang belum dibayar. Stok dan voucher dikembalikan server.
  Future<void> cancelOrder(String orderId) async {
    try {
      _decode(
        await _api.post('/katalog/api/orders/$orderId/cancel/', body: const {}),
      );
    } on ApiException catch (error) {
      if (error.statusCode < 500) rethrow;
      throw ApiException(
        statusCode: error.statusCode,
        message: 'Pesanan belum bisa dibatalkan. Coba lagi sebentar.',
      );
    }
  }

  Map<String, dynamic> _decode(dynamic response) {
    if (response.statusCode >= 200 && response.statusCode < 300) {
      if (response.body.isEmpty) return <String, dynamic>{};
      final decoded = jsonDecode(response.body);
      return decoded is Map<String, dynamic> ? decoded : <String, dynamic>{};
    }
    final fallback = response.statusCode == 401
        ? 'Sesi akun sudah tidak berlaku. Masuk kembali sebelum melanjutkan checkout.'
        : response.statusCode == 403
        ? 'Sesi login tidak berlaku atau akses katalog ditolak.'
        : response.statusCode >= 500
        ? 'Server gagal memproses permintaan (HTTP ${response.statusCode}).'
        : 'Permintaan gagal (${response.statusCode}).';
    var message = fallback;
    try {
      final decoded = jsonDecode(response.body);
      // Do not show raw server exception details for 5xx responses. They can
      // contain internal paths, configuration, or provider credentials.
      if (decoded is Map && response.statusCode < 500) {
        for (final key in const ['error', 'detail', 'message']) {
          final value = decoded[key];
          if (value is String && value.trim().isNotEmpty) {
            final normalized = value.trim().toLowerCase();
            final missingCredentials = normalized.contains(
              'authentication credentials were not provided',
            );
            message =
                (response.statusCode == 401 ||
                    response.statusCode == 403 && missingCredentials)
                ? 'Sesi akun tidak dikenali oleh server. Masuk kembali, lalu ulangi checkout.'
                : value.trim();
            break;
          }
        }
        if (message == fallback && response.statusCode < 500) {
          final errors = decoded['errors'] is Map
              ? decoded['errors'] as Map
              : decoded;
          final details = <String>[];
          for (final entry in errors.entries) {
            if (const {
              'code',
              'status',
              'traceback',
            }.contains('${entry.key}')) {
              continue;
            }
            final value = entry.value;
            if (value is String && value.trim().isNotEmpty) {
              details.add('${entry.key}: ${value.trim()}');
            } else if (value is List) {
              for (final item in value) {
                if (item is String && item.trim().isNotEmpty) {
                  details.add('${entry.key}: ${item.trim()}');
                }
              }
            }
          }
          if (details.isNotEmpty) message = details.join('\n');
        }
      }
    } catch (_) {
      // Keep the safe status-specific fallback for non-JSON responses.
    }
    throw ApiException(statusCode: response.statusCode, message: message);
  }
}

int _integer(dynamic value) =>
    value is num ? value.round() : int.tryParse('$value') ?? 0;

String? _absoluteUrl(String? value, String baseUrl) {
  if (value == null || value.isEmpty || value == 'null') return null;
  final uri = Uri.tryParse(value);
  if (uri == null) return null;
  return uri.hasScheme ? value : Uri.parse(baseUrl).resolve(value).toString();
}
