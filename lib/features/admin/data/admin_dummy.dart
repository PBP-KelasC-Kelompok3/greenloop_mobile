/// Data contoh layar Admin (M21, M32–M37), diambil dari Figma.
///
/// Semua kelas di sini immutable; layar menyimpan salinannya di state dan
/// mengganti item lewat [copyWith]. Saat API admin siap, ganti sumber data
/// awal dengan service.
library;

enum ApplicantStatus { waiting, approved, rejected }

class CourierApplicant {
  const CourierApplicant({
    required this.name,
    required this.initials,
    required this.registeredAt,
    required this.plateNumber,
    required this.vehicleType,
    this.status = ApplicantStatus.waiting,
  });

  final String name;
  final String initials;
  final String registeredAt;
  final String plateNumber;
  final String vehicleType;
  final ApplicantStatus status;

  CourierApplicant copyWith({ApplicantStatus? status}) => CourierApplicant(
        name: name,
        initials: initials,
        registeredAt: registeredAt,
        plateNumber: plateNumber,
        vehicleType: vehicleType,
        status: status ?? this.status,
      );
}

/// Warna kemasan di thumbnail produk.
enum ProductTint { green, amber }

class AdminProduct {
  const AdminProduct({
    required this.name,
    required this.description,
    required this.priceB2c,
    required this.priceB2b,
    required this.stock,
    required this.weightGrams,
    this.tint = ProductTint.green,
  });

  final String name;
  final String description;
  final int priceB2c;
  final int priceB2b;
  final int stock;
  final int weightGrams;
  final ProductTint tint;

  AdminProduct copyWith({
    String? name,
    String? description,
    int? priceB2c,
    int? priceB2b,
    int? stock,
    int? weightGrams,
  }) =>
      AdminProduct(
        name: name ?? this.name,
        description: description ?? this.description,
        priceB2c: priceB2c ?? this.priceB2c,
        priceB2b: priceB2b ?? this.priceB2b,
        stock: stock ?? this.stock,
        weightGrams: weightGrams ?? this.weightGrams,
        tint: tint,
      );
}

class AdminDummy {
  AdminDummy._();

  static const applicants = [
    CourierApplicant(
      name: 'Budi Santoso',
      initials: 'BS',
      registeredAt: '18 Nov 2026',
      plateNumber: 'B 1234 KZT',
      vehicleType: 'Motor Box',
    ),
    CourierApplicant(
      name: 'Agus Pratama',
      initials: 'AP',
      registeredAt: '17 Nov 2026',
      plateNumber: 'B 9087 PQR',
      vehicleType: 'Pickup Bak',
    ),
  ];

  static const products = [
    AdminProduct(
      name: 'Sabun Cuci Piring Eco-Enzyme',
      description: 'Dibuat dari eco-enzyme hasil fermentasi limbah buah mitra '
          'GreenLoop. 500 ml.',
      priceB2c: 32000,
      priceB2b: 26000,
      stock: 120,
      weightGrams: 500,
    ),
    AdminProduct(
      name: 'Sabun Mandi Batang Serai',
      description: 'Sabun batang serai untuk mandi, 100 g.',
      priceB2c: 28000,
      priceB2b: 22000,
      stock: 85,
      weightGrams: 100,
      tint: ProductTint.amber,
    ),
    AdminProduct(
      name: 'Sabun Mandi Batang Jeruk',
      description: 'Sabun batang jeruk untuk mandi, 100 g.',
      priceB2c: 29000,
      priceB2b: 23000,
      stock: 64,
      weightGrams: 100,
      tint: ProductTint.amber,
    ),
    AdminProduct(
      name: 'Refill Pouch 1L',
      description: 'Isi ulang sabun cuci piring eco-enzyme, 1 liter.',
      priceB2c: 55000,
      priceB2b: 45000,
      stock: 40,
      weightGrams: 1000,
    ),
    AdminProduct(
      name: 'Paket Amenitas Hotel',
      description: 'Paket sabun dan amenitas untuk kamar hotel.',
      priceB2c: 1250000,
      priceB2b: 1050000,
      stock: 12,
      weightGrams: 5000,
    ),
  ];

  static const pilotArea = 'Kota Depok';
}
