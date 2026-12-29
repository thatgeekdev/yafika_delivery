# Publicar na Google Play (teste interno)

Duas apps, dois pacotes, duas fichas na Play Console:

| | Cliente | Entregador |
|---|---|---|
| Nome | `Yafika` | `Yafika Entregador` |
| Pacote (não muda depois) | `mz.co.yafika.cliente` | `mz.co.yafika.entregador` |
| Ponto de entrada | `lib/main_cliente.dart` | `lib/main_entregador.dart` |

A Google Play pede um **`.aab`** (Android App Bundle) assinado, não um `.apk`.

## 1. Criar a chave de assinatura (uma só vez)

A chave identifica-te como autor das actualizações. **Sem ela não consegues actualizar a app.** Guarda o ficheiro `.jks` e as palavras-passe fora do projecto, com cópia (por exemplo no gestor de palavras-passe e num pen).

No Windows, abre o PowerShell (o `keytool` vem com o Android Studio):

```powershell
& "C:\Program Files\Android\Android Studio\jbr\bin\keytool.exe" -genkey -v -keystore $env:USERPROFILE\yafika-upload.jks -keyalg RSA -keysize 2048 -validity 10000 -alias yafika-upload
```

Responde às perguntas (nome, cidade…) e escolhe uma palavra-passe forte. Depois cria o ficheiro `android/key.properties` (o git ignora-o, nunca o envies):

```properties
storePassword=A_TUA_PALAVRA_PASSE
keyPassword=A_TUA_PALAVRA_PASSE
keyAlias=yafika-upload
storeFile=C:/Users/O_TEU_UTILIZADOR/yafika-upload.jks
```

Usa barras `/` no caminho. A mesma chave serve para as duas apps.

## 2. Gerar o `.aab`

O endereço da API fica gravado na app. Tem de ser o do servidor **estável** (HTTPS, com `/api/v1` no fim).

```powershell
flutter build appbundle --release --flavor cliente -t lib/main_cliente.dart --dart-define=API_BASE_URL=https://O-TEU-SERVIDOR/api/v1
flutter build appbundle --release --flavor entregador -t lib/main_entregador.dart --dart-define=API_BASE_URL=https://O-TEU-SERVIDOR/api/v1
```

Resultado:

- `build/app/outputs/bundle/clienteRelease/app-cliente-release.aab`
- `build/app/outputs/bundle/entregadorRelease/app-entregador-release.aab`

Se aparecer o aviso "release assinado com a chave de DEBUG", o `key.properties` não foi encontrado e a Google Play vai recusar o ficheiro.

**Versões:** em `pubspec.yaml`, `version: 0.1.0+1`. O número depois do `+` é o `versionCode` e **tem de subir em cada envio** (`+2`, `+3`…).

## 3. Criar cada app na Play Console

1. **Criar app**: nome (`Yafika` / `Yafika Entregador`), idioma predefinido Português, tipo **App**, **Gratuita**.
2. Aceitar as declarações. O nome do pacote fica definido com o primeiro `.aab` e já não muda.
3. Preencher as secções obrigatórias do painel inicial (a Console mostra a lista):
   - **Política de privacidade**: precisa de um endereço público. A app usa localização, telefone, nome e (entregador) fotografia e documento.
   - **Acesso à app**: escolhe "partes da app estão restritas" e dá uma conta de teste para os revisores (ver abaixo).
   - **Anúncios**: não tem.
   - **Classificação de conteúdo**: questionário curto, sem conteúdo sensível.
   - **Público-alvo**: maiores de 18 anos.
   - **Segurança dos dados**: declara que recolhe **telefone, nome, localização (aproximada e precisa, para a entrega) e, no entregador, fotografia e documento**. A ligação é cifrada (HTTPS) e o utilizador pode pedir a eliminação.
4. **Ficha da loja** (Presença na loja > Ficha principal):
   - Ícone **512×512**: `docs/play-store/icone-512.png`
   - Imagem de destaque **1024×500**: `docs/play-store/imagem-de-destaque-1024x500.png`
   - **Capturas de ecrã do telemóvel**: mínimo 2, tira-as da app real (não uso as ilustrações).
   - Descrições: ver o fim deste documento.

### Conta de teste para os revisores da Google

Os revisores não recebem SMS. Dá uma conta já verificada, criada pelo `DemoUsersSeeder`:

- Cliente: telefone `+258840000001` e a palavra-passe definida em `DEMO_PASSWORD`.
- Entregador: telefone `+258840000005` e a mesma palavra-passe.

O servidor tem de estar ligado e com os seeders corridos durante a revisão.

## 4. Teste interno com testadores (por e-mail)

1. Play Console > a app > **Testes > Teste interno**.
2. Separador **Testadores** > **Criar lista de e-mails** (por exemplo "Testadores Yafika") > cola os e-mails dos testadores, **um por linha ou separados por vírgula**. Têm de ser contas Google (Gmail). Máximo 100 no teste interno.
3. Marca a lista como activa e guarda.
4. **Criar nova versão** > carrega o `.aab` (aceita a assinatura pela Google Play, que é o predefinido) > nome da versão > **Guardar** > **Rever versão** > **Iniciar lançamento para teste interno**.
5. Copia o **link de adesão** (separador Testadores > "Copiar link") e envia aos testadores. Cada testador abre o link com a conta Google que está na lista, toca em **Tornar-se testador** e instala pela Play Store.

O teste interno fica disponível em minutos, sem revisão da Google. Os e-mails dos testadores ficam só na Console: não os guardes no repositório.

### Antes de publicar para todos (produção)

Contas pessoais novas costumam ter de correr primeiro um **teste fechado** com um número mínimo de testadores durante vários dias, antes de poderem pedir acesso à produção. O número e os dias mudam: confirma na Console (Painel > "Fazer o teste fechado").

## 5. Textos sugeridos

### Yafika (cliente)

**Descrição curta (até 80 caracteres):**
`Peça comida e compras na Beira e receba em casa. Rápido e fiável.`

**Descrição completa:**
```
Yafika é a forma mais simples de pedir às suas lojas favoritas da Beira e receber em casa.

• Descubra lojas e restaurantes abertos agora
• Escolha os produtos, veja o total e peça em poucos toques
• Acompanhe o pedido desde a preparação até à porta
• Guarde as suas moradas e repita pedidos com facilidade
• Avalie a loja e o entregador

Fast. Reliable. Delivered.
```

### Yafika Entregador

**Descrição curta:**
`Receba entregas na Beira, aceite pedidos e acompanhe os seus ganhos.`

**Descrição completa:**
```
Yafika Entregador é a app para quem entrega com a Yafika na Beira.

• Candidate-se com o seu documento e fotografia
• Receba pedidos de entrega perto de si e aceite os que quiser
• Siga o percurso passo a passo: loja, recolha e entrega
• Veja os seus ganhos e o dinheiro por entregar

Fast. Reliable. Delivered.
```

## 6. Verificações finais

- O servidor responde em `https://O-TEU-SERVIDOR/api/v1/health` com `"status": "ok"`.
- Os seeders de demonstração correram e a `DEMO_PASSWORD` é forte.
- `SMS_DRIVER=fixed` só funciona com `APP_ENV=staging`. Para testadores novos criarem conta, o código é o `OTP_FIXED_CODE`.
- `flutter analyze` e `flutter test` passam.
