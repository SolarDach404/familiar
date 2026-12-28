import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/providers.dart';
import '../../theme/widgets/glass_card.dart';
import '../common/widgets.dart';
import 'second_brain.dart';

/// Relie l'appli au site « second cerveau » et montre où en est l'envoi.
class SyncScreen extends ConsumerStatefulWidget {
  const SyncScreen({super.key});

  @override
  ConsumerState<SyncScreen> createState() => _SyncScreenState();
}

class _SyncScreenState extends ConsumerState<SyncScreen> {
  final _code = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _code.dispose();
    super.dispose();
  }

  Future<void> _link() async {
    final ok = await ref.read(secondBrainProvider.notifier).link(_code.text);
    if (!mounted) return;
    setState(() => _error = ok ? null : 'Ce code est incomplet. Copie-le en entier depuis le site.');
    if (ok) _code.clear();
  }

  @override
  Widget build(BuildContext context) {
    final status = ref.watch(secondBrainProvider);
    final sync = ref.read(secondBrainProvider.notifier);
    final last = DateTime.tryParse(ref.watch(appSettingsProvider)[syncLastKey] ?? '');
    final t = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('Second cerveau')),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        GlassCard(
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 16, children: [
            if (status.linked) ...[
              Text(status.sending ? 'Envoi en cours…' : (status.error ?? 'Appli reliée'),
                  style: t.textTheme.titleMedium?.copyWith(color: status.error == null ? null : t.colorScheme.error)),
              Text(last == null
                  ? 'Rien n\'a encore été envoyé.'
                  : 'Dernier envoi le ${DateFormat('d MMMM à HH:mm', 'fr_FR').format(last)}.'),
              const Text('Chaque dépense, revenu, virement ou compte part tout seul vers ton site. Les tickets photographiés sur le site arrivent ici, dans ton compte favori.'),
              FilledButton(onPressed: status.sending ? null : sync.sendNow, child: const Text('Envoyer maintenant')),
              TextButton(onPressed: sync.unlink, child: const Text('Délier l\'appli')),
            ] else ...[
              const Text('Sur ton site, ouvre Réglages, puis « Relier Budget ». Copie le code affiché et colle-le ici.'),
              TextField(
                controller: _code,
                autocorrect: false,
                enableSuggestions: false,
                minLines: 1,
                maxLines: 3,
                onChanged: (_) {
                  if (_error != null) setState(() => _error = null);
                },
                decoration: InputDecoration(labelText: 'Code de liaison', errorText: _error, errorMaxLines: 3),
              ),
              FilledButton(onPressed: _link, child: const Text('Relier')),
            ],
          ]),
        ),
        const SectionTitle('Ce qui est envoyé'),
        const GlassCard(
          child: Text('Tes comptes, tes opérations avec leurs notes, tes virements, tes paiements récurrents, tes catégories, tes budgets et tes réglages. '
              'L\'envoi est chiffré et va seulement à l\'adresse contenue dans ton code. Ton code PIN ne part jamais.'),
        ),
      ]),
    );
  }
}
