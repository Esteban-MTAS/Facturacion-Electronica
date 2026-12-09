// Dobles en memoria de los módulos de productos, historial de facturas,
// dashboard, noticias, foro, perfil, Mi empresa y tasas: ninguna prueba
// llama a la API real.

import 'dart:typed_data';

import 'package:flutter_riverpod/misc.dart';

import 'package:facturacion_electronica/core/errors/api_exception.dart';
import 'package:facturacion_electronica/features/auth/domain/entities/auth_user.dart';
import 'package:facturacion_electronica/features/company/application/company_providers.dart';
import 'package:facturacion_electronica/features/company/domain/company.dart';
import 'package:facturacion_electronica/features/dashboard/application/dashboard_providers.dart';
import 'package:facturacion_electronica/features/dashboard/domain/dashboard_stats.dart';
import 'package:facturacion_electronica/features/forum/application/forum_providers.dart';
import 'package:facturacion_electronica/features/forum/domain/forum.dart';
import 'package:facturacion_electronica/features/invoices/application/invoice_history_controller.dart';
import 'package:facturacion_electronica/features/invoices/domain/entities/invoice_record.dart';
import 'package:facturacion_electronica/features/invoices/domain/entities/issued_invoice.dart';
import 'package:facturacion_electronica/features/invoices/domain/repositories/invoice_history_repository.dart';
import 'package:facturacion_electronica/features/news/application/news_providers.dart';
import 'package:facturacion_electronica/features/news/domain/news.dart';
import 'package:facturacion_electronica/features/products/application/product_providers.dart';
import 'package:facturacion_electronica/features/products/domain/entities/product.dart';
import 'package:facturacion_electronica/features/products/domain/repositories/product_repository.dart';
import 'package:facturacion_electronica/features/profile/application/profile_providers.dart';
import 'package:facturacion_electronica/features/profile/data/profile_repository.dart';
import 'package:facturacion_electronica/features/rates/application/rates_providers.dart';
import 'package:facturacion_electronica/features/rates/domain/exchange_rates.dart';

mixin _Failable {
  ApiException? failure;

  void check() {
    final error = failure;
    if (error != null) throw error;
  }
}

class FakeProductRepository with _Failable implements ProductRepository {
  List<Product> products = [
    const Product(id: 'p1', nombre: 'Café molido 1 lb', precio: 45000),
    const Product(
      id: 'p2',
      nombre: 'Consultoría por hora',
      precio: 250000,
      codigo: 'SRV-01',
    ),
  ];

  int fetchCalls = 0;
  String? lastQuery;
  final List<ProductInput> created = [];
  final List<(String, ProductInput)> updated = [];
  final List<String> deleted = [];
  int _nextId = 100;

  @override
  Future<List<Product>> fetchProducts({String? query}) async {
    fetchCalls++;
    lastQuery = query;
    check();
    final q = (query ?? '').trim().toLowerCase();
    if (q.isEmpty) return List.of(products);
    return products
        .where(
          (p) =>
              p.nombre.toLowerCase().contains(q) ||
              (p.codigo ?? '').toLowerCase().contains(q),
        )
        .toList();
  }

  Product _fromInput(String id, ProductInput input) => Product(
    id: id,
    nombre: input.nombre.trim(),
    precio: input.precio,
    codigo: input.codigo.trim().isEmpty ? null : input.codigo.trim(),
    tasaItbis: input.tasaItbis,
    kind: input.kind,
    activo: input.activo,
  );

  @override
  Future<Product> create(ProductInput input) async {
    check();
    created.add(input);
    final product = _fromInput('p${_nextId++}', input);
    products = [...products, product];
    return product;
  }

  @override
  Future<Product> update(String id, ProductInput input) async {
    check();
    updated.add((id, input));
    final product = _fromInput(id, input);
    products = [for (final p in products) p.id == id ? product : p];
    return product;
  }

  @override
  Future<void> delete(String id) async {
    check();
    deleted.add(id);
    products = products.where((p) => p.id != id).toList();
  }
}

InvoiceRecord sampleRecord({
  String id = 'f1',
  String ncf = 'E320000000001',
  DgiiStatus estado = DgiiStatus.aceptado,
  int total = 118000,
  double? latitud,
  double? longitud,
  List<InvoiceAttachment> adjuntos = const [],
}) => InvoiceRecord(
  id: id,
  ncf: ncf,
  tipoEcf: '32',
  tipoNombre: 'Factura de Consumo',
  total: total,
  subtotal: 100000,
  totalItbis: 18000,
  estado: estado,
  fechaEmision: '2026-12-07',
  razonSocialReceptor: 'Ana Pérez',
  latitud: latitud,
  longitud: longitud,
  items: const [
    InvoiceRecordItem(
      linea: 1,
      descripcion: 'Café molido 1 lb',
      cantidad: 200,
      precioUnitario: 50000,
      itbis: 18000,
      subtotal: 100000,
    ),
  ],
  adjuntos: adjuntos,
);

class FakeInvoiceHistoryRepository
    with _Failable
    implements InvoiceHistoryRepository {
  List<InvoiceRecord> invoices = [
    sampleRecord(),
    sampleRecord(
      id: 'f2',
      ncf: 'E310000000002',
      estado: DgiiStatus.enviado,
      total: 59000,
    ),
  ];

  int pageCalls = 0;
  final List<String> detailCalls = [];
  final List<(String, int)> shareCalls = [];
  final List<String> uploads = [];
  final List<String> removed = [];
  InvoiceVerification verification = const InvoiceVerification(
    encontrada: true,
    valida: true,
    esMia: true,
    mensaje: 'Factura válida.',
    ncf: 'E320000000001',
  );
  final Uint8List pdf = Uint8List.fromList('%PDF-1.4\n'.codeUnits);

  @override
  Future<InvoicePage> fetchPage({int page = 1, int perPage = 20}) async {
    pageCalls++;
    check();
    final start = (page - 1) * perPage;
    final slice = invoices.skip(start).take(perPage).toList();
    return InvoicePage(facturas: slice, total: invoices.length, pagina: page);
  }

  @override
  Future<InvoiceRecord> fetchInvoice(String id) async {
    detailCalls.add(id);
    check();
    return invoices.firstWhere(
      (f) => f.id == id,
      orElse: () => throw const ApiException(
        message: 'La factura no existe.',
        statusCode: 404,
      ),
    );
  }

  @override
  Future<Uint8List> downloadPdf(String id) async {
    check();
    return pdf;
  }

  @override
  Future<InvoiceShareLink> share(String id, {int hours = 24}) async {
    shareCalls.add((id, hours));
    check();
    return const InvoiceShareLink(
      url: 'https://ejemplo.test/f/abc',
      whatsappUrl: 'https://wa.me/?text=abc',
      mailtoUrl: 'mailto:?body=abc',
    );
  }

  @override
  Future<InvoiceAttachment> uploadAttachment(
    String id, {
    required List<int> bytes,
    required String filename,
    required String categoria,
    String? descripcion,
  }) async {
    check();
    uploads.add('$id:$categoria:$filename');
    return InvoiceAttachment(
      id: 'a${uploads.length}',
      categoria: categoria,
      url: 'https://ejemplo.test/a/${uploads.length}.jpg',
    );
  }

  @override
  Future<void> deleteAttachment(String id, String attachmentId) async {
    check();
    removed.add('$id:$attachmentId');
  }

  @override
  Future<InvoiceVerification> verify({String? qr, String? ncf}) async {
    check();
    return verification;
  }
}

class FakeDashboardRepository with _Failable implements DashboardRepository {
  DashboardStats stats = const DashboardStats(
    facturas: 2,
    total: 177000,
    itbis: 27000,
    promedio: 88500,
    facturaMayor: 118000,
    clientes: 2,
    productos: 2,
    porEstado: {'aceptado': 1, 'enviado': 1},
    porTipo: [
      StatsPoint(label: '32', cantidad: 1, total: 118000),
      StatsPoint(label: '31', cantidad: 1, total: 59000),
    ],
    porMes: [StatsPoint(label: '2026-12', cantidad: 2, total: 177000)],
    porDia: [StatsPoint(label: '2026-12-07', cantidad: 2, total: 177000)],
    topClientes: [StatsRank(nombre: 'Ana Pérez', cantidad: 1, total: 118000)],
    topProductos: [
      StatsRank(nombre: 'Café molido 1 lb', cantidad: 2, total: 100000),
    ],
  );

  int calls = 0;

  @override
  Future<DashboardStats> fetchStats() async {
    calls++;
    check();
    return stats;
  }
}

class FakeNewsRepository with _Failable implements NewsRepository {
  List<NewsItem> news = [
    NewsItem(
      id: 1,
      titulo: 'La DGII amplía el plazo de facturación electrónica',
      descripcion: 'Nuevas fechas para los contribuyentes.',
      fecha: DateTime(2026, 12, 1),
      url: 'https://ejemplo.test/noticia/1',
    ),
    const NewsItem(id: 2, titulo: 'Qué es un e-CF', descripcion: 'Guía.'),
  ];

  @override
  Future<NewsPage> fetchPage({int page = 1, int perPage = 10}) async {
    check();
    final slice = news.skip((page - 1) * perPage).take(perPage).toList();
    return NewsPage(noticias: slice, total: news.length);
  }

  @override
  Future<NewsItem> fetchDetail(int id) async {
    check();
    final item = news.firstWhere((n) => n.id == id);
    return NewsItem(
      id: item.id,
      titulo: item.titulo,
      descripcion: item.descripcion,
      fecha: item.fecha,
      url: item.url,
      contenido: 'Contenido completo de la noticia ${item.id}.',
    );
  }
}

class FakeForumRepository with _Failable implements ForumRepository {
  List<ForumQuestion> questions = [
    const ForumQuestion(
      id: 'q1',
      titulo: '¿Cómo anulo una factura?',
      contenido: 'Emití una factura por error.',
      autor: 'Ana Pérez',
      matricula: '20240000',
      totalRespuestas: 1,
      respuestas: [
        ForumAnswer(
          id: 'r1',
          contenido: 'Con una nota de crédito.',
          autor: 'Luis',
        ),
      ],
    ),
  ];

  final List<(String?, bool)> searches = [];
  final List<(String, String)> asked = [];
  final List<(String, String)> answered = [];

  @override
  Future<List<ForumQuestion>> fetchQuestions({
    String? search,
    bool mine = false,
  }) async {
    searches.add((search, mine));
    check();
    final q = (search ?? '').toLowerCase();
    return questions
        .where((p) => q.isEmpty || p.titulo.toLowerCase().contains(q))
        .toList();
  }

  @override
  Future<ForumQuestion> fetchQuestion(String id) async {
    check();
    return questions.firstWhere((p) => p.id == id);
  }

  @override
  Future<void> ask({required String titulo, required String contenido}) async {
    check();
    asked.add((titulo, contenido));
  }

  @override
  Future<void> answer(String questionId, {required String contenido}) async {
    check();
    answered.add((questionId, contenido));
  }
}

class FakeProfileRepository with _Failable implements ProfileRepository {
  /// Si es `null`, el perfil usa el usuario de la sesión.
  AuthUser? user;
  final List<String> uploads = [];
  int deletes = 0;

  @override
  Future<AuthUser> fetchMe() async {
    check();
    final current = user;
    if (current == null) {
      throw const ApiException(message: 'Sin perfil en la prueba.');
    }
    return current;
  }

  @override
  Future<String> uploadPhoto({
    required List<int> bytes,
    required String filename,
  }) async {
    check();
    uploads.add(filename);
    return 'https://ejemplo.test/foto.jpg';
  }

  @override
  Future<void> deletePhoto() async {
    check();
    deletes++;
  }
}

class FakeCompanyRepository with _Failable implements CompanyRepository {
  Company company = const Company(
    configurada: false,
    nombre: 'Ana Pérez',
    correo: 'ana@correo.test',
    rncImpreso: '130000000',
    logoPorDefectoUrl: 'https://ejemplo.test/logo-defecto.png',
  );
  final List<CompanyInput> updates = [];
  final List<String> logoUploads = [];
  int logoDeletes = 0;
  int fetches = 0;

  @override
  Future<Company> fetch() async {
    fetches++;
    check();
    return company;
  }

  @override
  Future<Company> update(CompanyInput input) async {
    check();
    updates.add(input);
    company = Company(
      configurada: true,
      nombre: input.nombre.trim(),
      nombreComercial: input.nombreComercial.trim(),
      direccion: input.direccion.trim(),
      telefono: input.telefono.trim(),
      correo: input.correo.trim(),
      sitioWeb: input.sitioWeb.trim(),
      rncImpreso: company.rncImpreso,
      logoUrl: company.logoUrl,
      logoPorDefectoUrl: company.logoPorDefectoUrl,
    );
    return company;
  }

  @override
  Future<String> uploadLogo({
    required List<int> bytes,
    required String filename,
  }) async {
    check();
    logoUploads.add(filename);
    const url = 'https://ejemplo.test/logo.png';
    company = Company(
      configurada: company.configurada,
      nombre: company.nombre,
      rncImpreso: company.rncImpreso,
      logoUrl: url,
      logoPorDefectoUrl: company.logoPorDefectoUrl,
    );
    return url;
  }

  @override
  Future<void> deleteLogo() async {
    check();
    logoDeletes++;
  }
}

class FakeExchangeRatesRepository
    with _Failable
    implements ExchangeRatesRepository {
  static const _tasas = [
    ExchangeRate(moneda: 'EUR', nombre: 'Euro', dopPorUnidad: 66.5),
    ExchangeRate(moneda: 'JPY', nombre: 'Yen japonés', dopPorUnidad: 0.3921),
    ExchangeRate(
      moneda: 'USD',
      nombre: 'Dólar estadounidense',
      dopPorUnidad: 61.315838,
    ),
  ];

  int fetches = 0;
  final List<(int, String, String)> conversions = [];

  @override
  Future<ExchangeRates> fetchRates() async {
    fetches++;
    check();
    return const ExchangeRates(base: 'DOP', tasas: _tasas, fuente: 'prueba');
  }

  @override
  Future<ExchangeRates> convert({
    required int montoCentesimas,
    required String de,
    required String a,
  }) async {
    check();
    conversions.add((montoCentesimas, de, a));
    return ExchangeRates(
      base: 'DOP',
      tasas: _tasas,
      conversion: CurrencyConversion(
        monto: montoCentesimas / 100,
        de: de,
        a: a,
        resultado: 6131.58,
        tasa: 61.315838,
      ),
    );
  }
}

/// Dobles de todos los módulos con sus overrides.
class ModuleTestDoubles {
  final products = FakeProductRepository();
  final history = FakeInvoiceHistoryRepository();
  final dashboard = FakeDashboardRepository();
  final news = FakeNewsRepository();
  final forum = FakeForumRepository();
  final profile = FakeProfileRepository();
  final company = FakeCompanyRepository();
  final rates = FakeExchangeRatesRepository();

  List<Override> get overrides => [
    productRepositoryProvider.overrideWithValue(products),
    invoiceHistoryRepositoryProvider.overrideWithValue(history),
    dashboardRepositoryProvider.overrideWithValue(dashboard),
    newsRepositoryProvider.overrideWithValue(news),
    forumRepositoryProvider.overrideWithValue(forum),
    profileRepositoryProvider.overrideWithValue(profile),
    companyRepositoryProvider.overrideWithValue(company),
    exchangeRatesRepositoryProvider.overrideWithValue(rates),
  ];
}
