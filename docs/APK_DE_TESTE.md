# APK de teste contra uma API hospedada

Este guia gera um APK para cada app e instala-os em telemóveis Android sem passar pela Google Play.

## Antes de gerar

- A API tem de estar publicada com **HTTPS**. O Android bloqueia ligações `http://` em apps de release.
- Abre no browser do telemóvel o endereço `https://O-TEU-ENDERECO/api/v1/health`. Se responder, a API está pronta.
- O ficheiro `android/app/src/main/AndroidManifest.xml` já declara a permissão `INTERNET`, por isso o APK de release consegue ligar à rede.

## Gerar os dois APK

Troca `O-TEU-ENDERECO` pelo endereço da API (sem a barra final):

```bash
flutter build apk --release --flavor cliente -t lib/main_cliente.dart \
  --dart-define=API_BASE_URL=https://O-TEU-ENDERECO/api/v1

flutter build apk --release --flavor entregador -t lib/main_entregador.dart \
  --dart-define=API_BASE_URL=https://O-TEU-ENDERECO/api/v1
```

Os ficheiros ficam em `build/app/outputs/flutter-apk/`:

- `app-cliente-release.apk`
- `app-entregador-release.apk`

As duas apps têm identificadores diferentes (`mz.co.yafika.cliente` e `mz.co.yafika.entregador`), por isso podem estar instaladas no mesmo telemóvel ao mesmo tempo.

## Instalar

1. Envia o ficheiro ao telemóvel (WhatsApp, Google Drive, cabo USB).
2. Abre-o. O Android pede para permitir "instalar apps desconhecidas" para a app que o abriu; aceita só para esta instalação.
3. Se o Google Play Protect avisar, escolhe "Instalar mesmo assim". O APK de teste é assinado com a chave de depuração.

## Entrar nos testes

Nestes testes entra-se com as **contas de demonstração** da API (ver `docs/19_TESTAR_A_API.md` no repositório da API). Não se criam contas novas: o código de verificação por SMS só fica no ficheiro de log do servidor, e quem testa não o recebe.

## Antes de publicar na Google Play

Os identificadores `mz.co.yafika.cliente` e `mz.co.yafika.entregador` ficam para sempre depois da primeira publicação. Confirma-os antes disso. O APK de release também tem de passar a ser assinado com uma chave própria (hoje usa a de depuração).
