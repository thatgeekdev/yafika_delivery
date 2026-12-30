import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:yafika_delivery/app.dart';
import 'package:yafika_delivery/core/config/app_flavor.dart';
import 'package:yafika_delivery/core/config/config_providers.dart';
import 'package:yafika_delivery/core/network/api_exception.dart';
import 'package:yafika_delivery/core/session/session_controller.dart';
import 'package:yafika_delivery/core/widgets/user_avatar.dart';
import 'package:yafika_delivery/features/auth/data/auth_user.dart';
import 'package:yafika_delivery/features/cart/data/cart_store.dart';
import 'package:yafika_delivery/features/catalog/data/catalog_repository.dart';
import 'package:yafika_delivery/features/courier/presentation/photo_picker.dart';
import 'package:yafika_delivery/features/order/data/order_repository.dart';

import '../../support/catalog_fakes.dart';
import '../../support/courier_fakes.dart';
import '../../support/order_fakes.dart';
import '../../support/screen.dart';
import '../../support/session_fakes.dart';

const userWithPhoto = AuthUser(
  id: 12,
  name: 'Maria Joaquina',
  phone: '+258841234567',
  status: 'active',
  roles: ['cliente'],
  avatarUrl: 'http://api.test/media/1/abcdef123456',
);

Future<FakeSession> pumpAccount(
  WidgetTester tester, {
  AuthUser user = testUser,
  FakePhotoPicker? picker,
  ApiException? error,
}) async {
  useTallScreen(tester);
  final session = FakeSession(SignedIn(user), error: error);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        appFlavorProvider.overrideWithValue(AppFlavor.cliente),
        sessionControllerProvider.overrideWith(() => session),
        photoPickerProvider.overrideWithValue(picker ?? FakePhotoPicker(['/tmp/perfil.jpg'])),
        catalogRepositoryProvider.overrideWithValue(FakeCatalogRepository()),
        cartStoreProvider.overrideWithValue(InMemoryCartStore()),
        orderRepositoryProvider.overrideWithValue(FakeOrderRepository()),
      ],
      child: const YafikaApp(),
    ),
  );
  await tester.pumpAndSettle();
  await tester.tap(find.byKey(const Key('tab-account')));
  await tester.pumpAndSettle();
  return session;
}

void main() {
  group('UserAvatar.initials', () {
    test('uses first and last name, or the only letter', () {
      expect(UserAvatar.initials('Maria Joaquina'), 'MJ');
      expect(UserAvatar.initials('Ana Paula Sitoe'), 'AS');
      expect(UserAvatar.initials('Carlos'), 'C');
      expect(UserAvatar.initials('   '), '?');
    });
  });

  group('profile photo', () {
    testWidgets('without a photo the header shows the initials', (tester) async {
      await pumpAccount(tester);

      expect(find.byKey(const Key('profile-photo')), findsOneWidget);
      expect(find.text('MJ'), findsOneWidget);
      expect(find.byKey(const Key('user-avatar-image')), findsNothing);
    });

    testWidgets('with a photo the header loads the picture', (tester) async {
      await pumpAccount(tester, user: userWithPhoto);

      expect(find.byKey(const Key('user-avatar-image')), findsOneWidget);
    });

    testWidgets('choosing from the gallery sends the photo', (tester) async {
      final picker = FakePhotoPicker(['/tmp/perfil.jpg']);
      final session = await pumpAccount(tester, picker: picker);

      await tester.tap(find.byKey(const Key('profile-photo')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('profile-photo-remove')), findsNothing);

      await tester.tap(find.byKey(const Key('profile-photo-gallery')));
      await tester.pumpAndSettle();

      expect(picker.sources, [PhotoSource.gallery]);
      expect(session.calls.last, {'action': 'updateAvatar', 'path': '/tmp/perfil.jpg'});
      expect(find.text('Foto atualizada.'), findsOneWidget);
      expect(find.byKey(const Key('user-avatar-image')), findsOneWidget);
    });

    testWidgets('taking a photo uses the camera', (tester) async {
      final picker = FakePhotoPicker(['/tmp/camara.jpg']);
      await pumpAccount(tester, picker: picker);

      await tester.tap(find.byKey(const Key('profile-photo')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('profile-photo-camera')));
      await tester.pumpAndSettle();

      expect(picker.sources, [PhotoSource.camera]);
    });

    testWidgets('cancelling the picker changes nothing', (tester) async {
      final session = await pumpAccount(tester, picker: FakePhotoPicker([null]));

      await tester.tap(find.byKey(const Key('profile-photo')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('profile-photo-gallery')));
      await tester.pumpAndSettle();

      expect(session.calls, isEmpty);
      expect(find.text('Foto atualizada.'), findsNothing);
    });

    testWidgets('a server error is shown in plain Portuguese', (tester) async {
      await pumpAccount(
        tester,
        error: const ApiException(code: 'validation_failed', message: 'A foto é demasiado grande. O máximo é 5 MB.'),
      );

      await tester.tap(find.byKey(const Key('profile-photo')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('profile-photo-gallery')));
      await tester.pumpAndSettle();

      expect(find.text('A foto é demasiado grande. O máximo é 5 MB.'), findsOneWidget);
      expect(find.text('MJ'), findsOneWidget);
    });

    testWidgets('with a photo, it can be removed', (tester) async {
      final session = await pumpAccount(tester, user: userWithPhoto);

      await tester.tap(find.byKey(const Key('profile-photo')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('profile-photo-remove')));
      await tester.pumpAndSettle();

      expect(session.calls.last, {'action': 'removeAvatar'});
      expect(find.text('Foto removida.'), findsOneWidget);
      expect(find.text('MJ'), findsOneWidget);
    });
  });
}
