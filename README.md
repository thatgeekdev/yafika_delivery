# Yafika — apps móveis

Apps Flutter da **Yafika Delivery Market**, marketplace de entregas para a Beira, Moçambique.

| App | Ponto de entrada | Para quem |
| --- | --- | --- |
| Yafika | `lib/main_cliente.dart` | Clientes que fazem pedidos |
| Yafika Entregador | `lib/main_entregador.dart` | Entregadores |

O backend está em [`thatgeekdev/yafika_api`](https://github.com/thatgeekdev/yafika_api).

## Requisitos

- Flutter 3.32 ou superior (estável) e Dart 3.8 ou superior. Verificar com `flutter --version`.
- Android Studio com emulador Android, ou um telemóvel com depuração USB. iOS só em macOS.

## Arrancar

```bash
flutter pub get
flutter run -t lib/main_cliente.dart --dart-define=API_BASE_URL=http://10.0.2.2:8000/api/v1
```

`10.0.2.2` é o computador visto pelo emulador Android. Num telemóvel real, usar o IP do computador na rede.

Para a app do entregador:

```bash
flutter run --flavor entregador -t lib/main_entregador.dart --dart-define=API_BASE_URL=http://10.0.2.2:8000/api/v1
```

Para gerar os APK de teste contra uma API hospedada, ver [`docs/APK_DE_TESTE.md`](docs/APK_DE_TESTE.md).

## Qualidade

```bash
flutter analyze
flutter test
```

## Estrutura

```text
lib/
  core/       rede, tema, navegação, configuração
  features/   uma pasta por funcionalidade (dados + apresentação)
docs/
  prototipo/  protótipo visual inicial (só referência)
```

## Convenções

- Branches de trabalho a partir de `develop` (`fase-N/assunto`); o merge é por pull request.
- Commits no formato `tipo(âmbito): descrição` (`feat`, `fix`, `test`, `refactor`, `chore`, `docs`, `ci`).
- Nada de segredos no repositório: configuração por `--dart-define`.
