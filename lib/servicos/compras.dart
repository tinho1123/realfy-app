import 'dart:async';

import 'package:in_app_purchase/in_app_purchase.dart';
import 'package:in_app_purchase_android/in_app_purchase_android.dart';

import '../l10n/tr.dart';

/// Produtos do Realfy. Os mesmos ids precisam ser cadastrados na Play Console.
///
/// | id                   | tipo na Play Console        | libera |
/// |----------------------|-----------------------------|--------|
/// | monte_seu_treino     | produto único (não consumível) | montar o próprio treino |
/// | monte_sua_nutricao   | produto único (não consumível) | gerar o plano alimentar com IA (limite mensal) |
/// | realfy_premium       | assinatura (plano base mensal) | coach IA + foto com IA + os dois acima |
const produtoMonteSeuTreino = 'monte_seu_treino';
const produtoMonteSuaNutricao = 'monte_sua_nutricao';
const produtoPremium = 'realfy_premium';

const todosProdutos = {produtoMonteSeuTreino, produtoMonteSuaNutricao, produtoPremium};

/// Liga a cobrança pela Google Play na compilação: `--dart-define=COBRANCA_REAL=true`.
/// Só funciona com o app instalado pela Play Store (ou teste interno) e os produtos cadastrados.
const cobrancaRealLigada = bool.fromEnvironment('COBRANCA_REAL');

/// Uma compra feita (ou restaurada). O [token] é o "purchase token" da Google Play:
/// o servidor do coach usa ele para conferir com a Google se a compra vale.
class Compra {
  final String produto;
  final String token;
  const Compra(this.produto, this.token);

  bool get assinatura => produto == produtoPremium;

  Map<String, dynamic> toJson() => {'produto': produto, 'token': token};
  factory Compra.fromJson(Map j) => Compra('${j['produto']}', '${j['token'] ?? ''}');
}

/// Resultado de um pedido de compra.
class ResultadoCompra {
  final Compra? compra;

  /// Mensagem para a pessoa quando não concluiu (cancelou, pagamento pendente, erro).
  final String? aviso;
  const ResultadoCompra({this.compra, this.aviso});
}

/// Compras dentro do app. As telas só perguntam ao [Diario] o que está liberado;
/// quem fala com a Play Store é a implementação desta interface.
abstract class Loja {
  /// true quando a cobrança é real (Play Billing). false = modo de teste.
  bool get cobrancaReal;

  /// Preço para mostrar na tela (vem da Play Store quando a cobrança for real).
  Future<String?> preco(String produto);

  /// Abre o pagamento. [conta] (id da conta do app) vai gravado na compra da Play
  /// (obfuscatedAccountId), para o servidor saber de qual conta ela é.
  Future<ResultadoCompra> comprar(String produto, {String? conta});

  /// Compras ativas nesta conta Google (reinstalar, trocar de celular, assinatura renovada).
  /// Retorna null se não deu para perguntar (sem internet, Play indisponível): aí nada muda no app.
  Future<List<Compra>?> restaurar();
}

/// Modo de teste: não cobra nada e não fala com a Play Store.
/// As compras únicas liberam sem cobrar (com aviso na tela). O premium não libera sozinho:
/// sem a Play, quem tem o código de acesso do servidor é que usa a IA.
class LojaTeste implements Loja {
  @override
  bool get cobrancaReal => false;

  @override
  Future<String?> preco(String produto) async => null;

  @override
  Future<ResultadoCompra> comprar(String produto, {String? conta}) async => produto == produtoPremium
      ? ResultadoCompra(aviso: tr('A assinatura ainda não está ligada nesta versão do app.'))
      : ResultadoCompra(compra: Compra(produto, ''));

  @override
  Future<List<Compra>?> restaurar() async => null;
}

/// Cobrança real pelo Google Play Billing (pacote in_app_purchase).
class LojaPlay implements Loja {
  final InAppPurchase _iap = InAppPurchase.instance;
  final Map<String, ProductDetails> _detalhes = {};
  StreamSubscription<List<PurchaseDetails>>? _escuta;
  Completer<ResultadoCompra>? _pedido;
  String? _produtoPedido;

  /// Chamado quando uma compra chega fora de um pedido (ex.: pagamento pendente que foi aprovado depois).
  void Function(Compra)? aoComprar;

  @override
  bool get cobrancaReal => true;

  void iniciar() {
    _escuta ??= _iap.purchaseStream.listen(_tratar, onError: (_) => _fechar(ResultadoCompra(aviso: tr('A compra não foi concluída.'))));
  }

  void _fechar(ResultadoCompra r) {
    final p = _pedido;
    _pedido = null;
    _produtoPedido = null;
    if (p != null && !p.isCompleted) p.complete(r);
  }

  Future<void> _tratar(List<PurchaseDetails> compras) async {
    for (final p in compras) {
      switch (p.status) {
        case PurchaseStatus.purchased:
        case PurchaseStatus.restored:
          // Confirma a compra na Play (senão ela devolve o dinheiro em 3 dias).
          if (p.pendingCompletePurchase) await _iap.completePurchase(p);
          final c = Compra(p.productID, p.verificationData.serverVerificationData);
          if (_produtoPedido == p.productID) {
            _fechar(ResultadoCompra(compra: c));
          } else {
            aoComprar?.call(c);
          }
        case PurchaseStatus.pending:
          if (_produtoPedido == p.productID) {
            _fechar(ResultadoCompra(aviso: tr('Pagamento pendente. Assim que a Google Play confirmar, o Realfy libera sozinho.')));
          }
        case PurchaseStatus.error:
          if (p.pendingCompletePurchase) await _iap.completePurchase(p);
          if (_produtoPedido == p.productID) _fechar(ResultadoCompra(aviso: tr('A compra não foi concluída. Tente de novo.')));
        case PurchaseStatus.canceled:
          if (p.pendingCompletePurchase) await _iap.completePurchase(p);
          if (_produtoPedido == p.productID) _fechar(const ResultadoCompra());
      }
    }
  }

  Future<bool> _carregar() async {
    if (_detalhes.length == todosProdutos.length) return true;
    if (!await _iap.isAvailable()) return false;
    final r = await _iap.queryProductDetails(todosProdutos);
    for (final d in r.productDetails) {
      // Assinatura com várias ofertas vem repetida: fica a primeira (plano base mensal).
      _detalhes.putIfAbsent(d.id, () => d);
    }
    return _detalhes.isNotEmpty;
  }

  @override
  Future<String?> preco(String produto) async {
    try {
      await _carregar();
    } catch (_) {}
    return _detalhes[produto]?.price;
  }

  @override
  Future<ResultadoCompra> comprar(String produto, {String? conta}) async {
    iniciar();
    try {
      if (!await _carregar()) return ResultadoCompra(aviso: tr('A Google Play não está disponível neste celular.'));
      final d = _detalhes[produto];
      if (d == null) return ResultadoCompra(aviso: tr('Produto ainda não disponível na Google Play.'));
      _fechar(const ResultadoCompra());
      _produtoPedido = produto;
      final pedido = _pedido = Completer<ResultadoCompra>();
      // Assinaturas também usam buyNonConsumable no in_app_purchase.
      final abriu = await _iap.buyNonConsumable(
        purchaseParam: PurchaseParam(productDetails: d, applicationUserName: conta),
      );
      if (!abriu) _fechar(ResultadoCompra(aviso: tr('Não consegui abrir o pagamento.')));
      return await pedido.future.timeout(
        const Duration(minutes: 10),
        onTimeout: () => ResultadoCompra(aviso: tr('A compra demorou demais. Toque em restaurar.')),
      );
    } catch (_) {
      _fechar(const ResultadoCompra());
      return ResultadoCompra(aviso: tr('A compra não foi concluída. Tente de novo.'));
    }
  }

  @override
  Future<List<Compra>?> restaurar() async {
    iniciar();
    try {
      if (!await _iap.isAvailable()) return null;
      final r = await _iap.getPlatformAddition<InAppPurchaseAndroidPlatformAddition>().queryPastPurchases();
      if (r.error != null) return null;
      final out = <Compra>[];
      for (final p in r.pastPurchases) {
        if (p.status != PurchaseStatus.purchased && p.status != PurchaseStatus.restored) continue;
        if (p.pendingCompletePurchase) await _iap.completePurchase(p);
        // Na Play, uma compra pode ter mais de um produto; cada um vira uma Compra com o mesmo token.
        for (final id in p.billingClientPurchase.products) {
          if (todosProdutos.contains(id)) out.add(Compra(id, p.verificationData.serverVerificationData));
        }
      }
      return out;
    } catch (_) {
      return null;
    }
  }
}
