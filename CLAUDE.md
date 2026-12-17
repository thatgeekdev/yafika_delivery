# Yafika (app) — instruções para agentes de código

Apps Flutter da Yafika Delivery Market, marketplace de entregas para a Beira, Moçambique ("Fast. Reliable. Delivered."). Um só projecto, duas apps: **Yafika** (cliente) e **Yafika Entregador**.

O backend está noutro repositório: `thatgeekdev/yafika_api` (Laravel 13). O contrato da API e as regras de negócio estão em `docs/` desse repositório; o plano de trabalho é `docs/16_PLANO_MVP.md` lá. Cada linha das tabelas do plano é um commit.

## Aprovação e autoria (obrigatório)

- **Nada é escrito no repositório sem aprovação explícita do dono do projecto.** Antes de cada commit: explicar o que vai ser feito e porquê. Depois: mostrar o diff e o resultado de `flutter analyze` e `flutter test`.
- O push vai sempre para uma branch de trabalho criada a partir de `develop`. Nunca para `main` nem `develop` directamente. O merge é feito pelo dono, por pull request.
- **Autoria:** commits, mensagens e pull requests ficam em nome do dono do projecto. Não acrescentar linhas `Co-Authored-By`, assinaturas, links de sessão nem menções a ferramentas de IA em commits, pull requests ou ficheiros.
- Nunca `git push --force`. Não instalar pacotes nem fazer actualizações major sem autorização.

## Comandos

```bash
flutter pub get
flutter analyze
flutter test
flutter run -t lib/main_cliente.dart --dart-define=API_BASE_URL=http://10.0.2.2:8000/api/v1
flutter run --flavor entregador -t lib/main_entregador.dart --dart-define=API_BASE_URL=http://10.0.2.2:8000/api/v1
```

Cada app é um `productFlavor` Android (`cliente`, por omissão, e `entregador`) com o seu `applicationId`. APK de teste: `docs/APK_DE_TESTE.md`.

Não declarar um commit pronto se `flutter analyze` e `flutter test` não correram. Distinguir PASS, FAIL e NOT RUN.

## Regras de engenharia

- **O backend é a autoridade** para preços, totais, comissões, permissões e estados. A app mostra; não decide.
- **Dinheiro** em centavos inteiros (campos `*_minor`) com `currency` (MZN). Nunca `double`. Formatar só na apresentação.
- **Datas** chegam em ISO 8601 UTC; apresentar em `Africa/Maputo`.
- **Segredos**: nunca no código nem no repositório. Configuração por `--dart-define`. O token de sessão fica em armazenamento seguro, nunca em `SharedPreferences` nem em logs.
- **Rede**: um só cliente HTTP (`lib/core/network/`). Erros da API chegam como excepção tipada; nenhum ecrã mostra texto técnico ao utilizador.
- **Estrutura**: `lib/core/` (rede, tema, navegação, configuração) e `lib/features/<funcionalidade>/` (dados + apresentação). Estado com Riverpod, navegação com go_router.
- Código simples e testável. Textos em português de Moçambique.

## Protótipo

`docs/prototipo/main.dart` é o protótipo visual inicial (referência de cores e ecrãs). Não é compilado nem faz parte da app.
