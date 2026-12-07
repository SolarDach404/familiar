// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for French (`fr`).
class AppLocalizationsFr extends AppLocalizations {
  AppLocalizationsFr([String locale = 'fr']) : super(locale);

  @override
  String get appTitle => 'Mon budget';

  @override
  String get tabHome => 'Accueil';

  @override
  String get tabTransactions => 'Opérations';

  @override
  String get tabReports => 'Rapports';

  @override
  String get tabMore => 'Plus';

  @override
  String get addExpense => 'Ajouter une dépense';

  @override
  String get lockTitle => 'Appli verrouillée';

  @override
  String get dailyReminderBody => 'Pense à noter tes dépenses du jour.';
}
