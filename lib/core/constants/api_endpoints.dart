abstract final class ApiEndpoints {
  // Usuarios y autenticación
  static const register = '/usuarios';
  static const login = '/auth/login';
  static const resetPassword = '/auth/reset';
  static const changePassword = '/auth/cambiar-clave';
  static const me = '/auth/me';
  static const logout = '/auth/logout';
  static const profilePhoto = '/auth/me/foto';

  // Clientes
  static const clients = '/clientes';

  static String client(String id) => '/clientes/${_encode(id)}';

  // Productos
  static const products = '/productos';

  static String product(String id) => '/productos/${_encode(id)}';

  // Facturas
  static const invoices = '/facturas';
  static const calculateInvoice = '/facturas/calcular';
  static const nearbyInvoices = '/facturas/cercanas';
  static const verifyInvoice = '/facturas/verificar';

  static String invoice(String id) => '/facturas/${_encode(id)}';

  static String invoicePdf(String id) => '${invoice(id)}/pdf';

  static String invoiceStatus(String id) => '${invoice(id)}/estado';

  static String creditNote(String id) => '${invoice(id)}/nota-credito';

  static String debitNote(String id) => '${invoice(id)}/nota-debito';

  static String invoiceAttachments(String id) => '${invoice(id)}/adjuntos';

  static String invoiceAttachment(String id, String attachmentId) =>
      '${invoiceAttachments(id)}/${_encode(attachmentId)}';

  static String shareInvoice(String id) => '${invoice(id)}/compartir';

  // Borradores
  static const drafts = '/borradores';

  static String draft(String id) => '/borradores/${_encode(id)}';

  static String draftPdf(String id) => '${draft(id)}/pdf';

  static String issueDraft(String id) => '${draft(id)}/emitir';

  // Dashboard
  static const statistics = '/estadisticas';

  // Catálogos y utilidades
  static const catalogs = '/catalogos';
  static const exchangeRates = '/tasas';

  static String catalog(String name) => '/catalogos/${_encode(name)}';

  static String rnc(String rnc) => '/rnc/${_encode(rnc)}';

  // Empresa
  static const company = '/empresa';
  static const companyLogo = '/empresa/logo';
  static const defaultLogo = '/empresa/logo-por-defecto';

  // Archivos públicos
  static String publicFile(String token) => '/archivos/${_encode(token)}';

  // Noticias y videos
  static const news = '/noticias';
  static const videos = '/videos';

  static String newsDetail(int id) => '/noticias/$id';

  // Foro
  static const forumQuestions = '/foro/preguntas';

  static String forumQuestion(String id) => '/foro/preguntas/${_encode(id)}';

  static String forumAnswers(String id) => '${forumQuestion(id)}/respuestas';

  static String _encode(String value) => Uri.encodeComponent(value);
}
