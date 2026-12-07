/// Compras dentro do app (pagamento único).
///
/// Hoje a cobrança NÃO está ligada: o app usa [LojaTeste], que libera sem cobrar
/// depois de a pessoa confirmar. Para cobrar de verdade, crie uma implementação com o
/// Google Play Billing (pacote `in_app_purchase`, produto "não consumível" com o id abaixo)
/// e troque em main.dart. As telas não mudam: elas só perguntam se o produto está liberado.
abstract class Loja {
  /// true quando a cobrança é real (Play Billing). false = modo de teste.
  bool get cobrancaReal;

  /// Preço para mostrar na tela (vem da Play Store quando a cobrança for real).
  Future<String?> preco(String produto);

  /// Abre o pagamento. Retorna true se a compra foi concluída.
  Future<bool> comprar(String produto);

  /// Compras já feitas nesta conta (para reinstalar ou trocar de celular).
  Future<Set<String>> restaurar();
}

/// Produto "Monte seu treino" (pagamento único). Mesmo id a cadastrar na Play Console.
const produtoMonteSeuTreino = 'monte_seu_treino';

/// Modo de teste: não cobra nada e não fala com a Play Store.
class LojaTeste implements Loja {
  @override
  bool get cobrancaReal => false;

  @override
  Future<String?> preco(String produto) async => null;

  @override
  Future<bool> comprar(String produto) async => true;

  @override
  Future<Set<String>> restaurar() async => {};
}
