/// The two apps built from this single Flutter project.
///
/// Each one has its own entry point (`lib/main_cliente.dart`,
/// `lib/main_entregador.dart`) and, from the publishing phase on, its own
/// Android application id.
enum AppFlavor {
  cliente(appName: 'Yafika', audienceLabel: 'Cliente'),
  entregador(appName: 'Yafika Entregador', audienceLabel: 'Entregador');

  const AppFlavor({required this.appName, required this.audienceLabel});

  /// Name shown to the user (launcher label, app bar, task switcher).
  final String appName;

  /// Short label for who the app is for.
  final String audienceLabel;
}
