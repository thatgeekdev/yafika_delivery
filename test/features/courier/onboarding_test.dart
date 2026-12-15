import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:yafika_delivery/app.dart';
import 'package:yafika_delivery/core/config/app_flavor.dart';
import 'package:yafika_delivery/core/config/config_providers.dart';
import 'package:yafika_delivery/core/network/api_client.dart';
import 'package:yafika_delivery/core/network/api_exception.dart';
import 'package:yafika_delivery/core/network/dio_factory.dart';
import 'package:yafika_delivery/core/session/session_controller.dart';
import 'package:yafika_delivery/features/courier/data/application_repository.dart';
import 'package:yafika_delivery/features/courier/data/courier_repository.dart';
import 'package:yafika_delivery/features/courier/presentation/courier_providers.dart';
import 'package:yafika_delivery/features/courier/presentation/photo_picker.dart';

import '../../support/courier_fakes.dart';
import '../../support/fake_http_adapter.dart';
import '../../support/session_fakes.dart';

Future<void> pumpGate(
  WidgetTester tester,
  FakeApplicationRepository applications, {
  FakePhotoPicker? picker,
}) async {
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        appFlavorProvider.overrideWithValue(AppFlavor.entregador),
        // A courier still waiting for approval has no courier role yet.
        sessionControllerProvider.overrideWith(() => FakeSession(const SignedIn(testUser))),
        applicationRepositoryProvider.overrideWithValue(applications),
        courierRepositoryProvider.overrideWithValue(FakeCourierRepository(online: true)),
        photoPickerProvider.overrideWithValue(picker ?? FakePhotoPicker()),
      ],
      child: const YafikaApp(),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> choosePhoto(WidgetTester tester, String key, {bool camera = true}) async {
  await tester.ensureVisible(find.byKey(Key(key)));
  await tester.tap(find.byKey(Key(key)));
  await tester.pumpAndSettle();
  await tester.tap(find.byKey(Key(camera ? 'photo-camera' : 'photo-gallery')));
  await tester.pumpAndSettle();
}

void main() {
  group('repository', () {
    ApplicationRepository repo(FakeHttpAdapter adapter) => ApplicationRepository(
      ApiClient(createDio(baseUrl: 'http://api.test/api/v1', adapter: adapter)),
    );

    test('no application yet is not an error', () async {
      final adapter = FakeHttpAdapter(
        (_) async => jsonResponse({
          'error': {'code': 'not_found', 'message': 'Ainda não enviou a candidatura a entregador.'},
        }, 404),
      );

      expect(await repo(adapter).fetch(), isNull);
    });

    test('reads the status and the rejection reason', () async {
      final adapter = FakeHttpAdapter(
        (_) async => jsonResponse({
          'data': {
            'status': 'rejected',
            'vehicle_type': 'mota',
            'plate': 'ABC 123 MC',
            'rejection_reason': 'Documento ilegível.',
          },
        }, 200),
      );

      final app = await repo(adapter).fetch();

      expect(app?.isRejected, isTrue);
      expect(app?.rejectionReason, 'Documento ilegível.');
    });
  });

  group('gate', () {
    testWidgets('a courier with no application sees the form', (tester) async {
      await pumpGate(tester, FakeApplicationRepository());

      expect(find.text('Seja entregador'), findsOneWidget);
      expect(find.byKey(const Key('plate')), findsOneWidget);
    });

    testWidgets('a pending application shows the waiting screen, not the home', (tester) async {
      await pumpGate(
        tester,
        FakeApplicationRepository(
          application: const CourierApplication(status: 'pending', vehicleType: 'mota', plate: 'ABC 123 MC'),
        ),
      );

      expect(find.byKey(const Key('application-pending')), findsOneWidget);
      expect(find.byKey(const Key('courier-online')), findsNothing);
    });

    testWidgets('a rejected application shows the reason and the form again', (tester) async {
      await pumpGate(
        tester,
        FakeApplicationRepository(
          application: const CourierApplication(
            status: 'rejected',
            vehicleType: 'mota',
            rejectionReason: 'Documento ilegível.',
          ),
        ),
      );

      expect(find.textContaining('Documento ilegível.'), findsOneWidget);
      expect(find.byKey(const Key('application-submit')), findsOneWidget);
    });

    testWidgets('an approved application opens the courier home', (tester) async {
      await pumpGate(
        tester,
        FakeApplicationRepository(
          application: const CourierApplication(status: 'approved', vehicleType: 'mota'),
        ),
      );

      expect(find.byKey(const Key('courier-online')), findsOneWidget);
    });

    testWidgets('checking again picks up the approval', (tester) async {
      final apps = FakeApplicationRepository(
        application: const CourierApplication(status: 'pending', vehicleType: 'mota'),
      );
      await pumpGate(tester, apps);

      apps.application = const CourierApplication(status: 'approved', vehicleType: 'mota');
      await tester.tap(find.byKey(const Key('application-refresh')));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('courier-online')), findsOneWidget);
    });
  });

  group('form', () {
    testWidgets('asks for the plate, then the photos, before sending anything', (tester) async {
      final apps = FakeApplicationRepository();
      await pumpGate(tester, apps);

      await tester.tap(find.byKey(const Key('application-submit')));
      await tester.pumpAndSettle();
      expect(find.text('Indique a matrícula do veículo.'), findsOneWidget);

      await tester.enterText(find.byKey(const Key('plate')), 'abc 123 mc');
      await tester.tap(find.byKey(const Key('application-submit')));
      await tester.pumpAndSettle();
      expect(find.text('Envie a fotografia do documento de identificação.'), findsOneWidget);

      await choosePhoto(tester, 'document-photo');
      await tester.tap(find.byKey(const Key('application-submit')));
      await tester.pumpAndSettle();
      expect(find.text('Envie uma fotografia do seu rosto.'), findsOneWidget);

      expect(apps.submitted, isEmpty);
    });

    testWidgets('sends the vehicle, the plate in capitals and both photos', (tester) async {
      final apps = FakeApplicationRepository();
      final picker = FakePhotoPicker();
      await pumpGate(tester, apps, picker: picker);

      await tester.enterText(find.byKey(const Key('plate')), 'abc 123 mc');
      await choosePhoto(tester, 'document-photo');
      await choosePhoto(tester, 'face-photo', camera: false);
      await tester.ensureVisible(find.byKey(const Key('application-submit')));
      await tester.tap(find.byKey(const Key('application-submit')));
      await tester.pumpAndSettle();

      expect(apps.submitted, [
        (vehicle: 'mota', plate: 'ABC 123 MC', document: '/tmp/doc.jpg', face: '/tmp/face.jpg'),
      ]);
      expect(picker.sources, [PhotoSource.camera, PhotoSource.gallery]);
      expect(find.byKey(const Key('application-pending')), findsOneWidget);
    });

    testWidgets('a bicycle has no plate', (tester) async {
      final apps = FakeApplicationRepository();
      await pumpGate(tester, apps);

      await tester.tap(find.byKey(const Key('vehicle-bicicleta')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('plate')), findsNothing);

      await choosePhoto(tester, 'document-photo');
      await choosePhoto(tester, 'face-photo');
      await tester.ensureVisible(find.byKey(const Key('application-submit')));
      await tester.tap(find.byKey(const Key('application-submit')));
      await tester.pumpAndSettle();

      expect(apps.submitted.single.vehicle, 'bicicleta');
      expect(apps.submitted.single.plate, isNull);
    });

    testWidgets('shows the server message when the photos are refused', (tester) async {
      final apps = FakeApplicationRepository()
        ..submitError = const ApiException(
          code: 'validation_failed',
          message: 'A fotografia do documento não pode ter mais de 5 MB.',
          statusCode: 422,
        );
      await pumpGate(tester, apps);

      await tester.enterText(find.byKey(const Key('plate')), 'ABC 123 MC');
      await choosePhoto(tester, 'document-photo');
      await choosePhoto(tester, 'face-photo');
      await tester.ensureVisible(find.byKey(const Key('application-submit')));
      await tester.tap(find.byKey(const Key('application-submit')));
      await tester.pumpAndSettle();

      expect(find.text('A fotografia do documento não pode ter mais de 5 MB.'), findsOneWidget);
      expect(find.byKey(const Key('application-submit')), findsOneWidget);
    });

    testWidgets('cancelling the camera keeps the form as it was', (tester) async {
      await pumpGate(tester, FakeApplicationRepository(), picker: FakePhotoPicker([null]));

      await choosePhoto(tester, 'document-photo');

      expect(find.text('Fotografia escolhida. Toque para trocar.'), findsNothing);
    });
  });
}
