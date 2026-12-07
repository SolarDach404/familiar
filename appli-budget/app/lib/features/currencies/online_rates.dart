export 'online_rates_stub.dart' if (dart.library.io) 'online_rates_io.dart';

/// Vrai seulement dans la version `online` (compilée avec --dart-define=ONLINE=true).
const onlineFlavor = bool.fromEnvironment('ONLINE');
