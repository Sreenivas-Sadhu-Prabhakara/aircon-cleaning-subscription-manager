import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../domain/canonical.dart';
import '../domain/chain.dart';
import '../domain/events.dart';
import '../domain/export.dart';
import 'action_sheets.dart';
import 'app_scope.dart';
import 'forms.dart';

/// The register itself: every entry, the chain check, and the exports.
class RegisterTab extends StatefulWidget {
  const RegisterTab({super.key});

  @override
  State<RegisterTab> createState() => _RegisterTabState();
}

class _RegisterTabState extends State<RegisterTab> {
  ChainVerdict? _verdict;

  @override
  Widget build(BuildContext context) {
    final store = RegisterScope.of(context);
    final view = store.view;
    final events = store.chain.events.reversed.toList();
    final verdict = _verdict;
    return ListView(
      padding: const EdgeInsets.fromLTRB(12, 4, 12, 24),
      children: <Widget>[
        SectionCard(
          title: 'Tamper-evidence',
          subtitle:
              'Each entry hashes the previous entry\'s hash together '
              'with its own contents, under a version-tagged canonical form '
              '($currentCanonicalForm). Checking re-walks the whole '
              'chain and names the entry where it stops matching.',
          children: <Widget>[
            if (verdict != null)
              NoticeBanner(
                severe: !verdict.isIntact,
                title: verdict.isIntact
                    ? 'The chain is intact'
                    : 'The chain breaks at entry ${verdict.breakAtSeq}',
                text: verdict.isIntact
                    ? '${verdict.entriesChecked} entries re-hashed and every '
                          'link matched.'
                    : verdict.reason!,
              ),
            const SizedBox(height: 8),
            OutlinedButton.icon(
              onPressed: () => setState(() => _verdict = store.verify()),
              icon: const Icon(Icons.verified_outlined),
              label: const Text('Check the chain'),
            ),
            const SizedBox(height: 8),
            Text(
              'Evidence, not protection: anyone who can rewrite the file can '
              'rewrite the chain with it. What they cannot do is change one '
              'entry and leave the rest standing.',
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ],
        ),
        SectionCard(
          title: 'Export',
          subtitle:
              'Copied to the clipboard, so it goes wherever you paste '
              'it and nowhere else. These are this tool\'s own working '
              'layouts, not a prescribed form.',
          children: <Widget>[
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: <Widget>[
                _ExportButton(label: 'Units CSV', make: () => unitsCsv(view)),
                _ExportButton(label: 'Blocks CSV', make: () => blocksCsv(view)),
                _ExportButton(
                  label: 'Register CSV',
                  make: () => registerCsv(view, store.chain.events),
                ),
                _ExportButton(
                  label: 'Referrals CSV',
                  make: () => referralsCsv(view),
                ),
              ],
            ),
          ],
        ),
        SectionCard(
          title: 'Entries',
          subtitle:
              '${store.chain.events.length} in the register, newest '
              'first. Nothing here can be edited or deleted; a mistake is '
              'superseded by a new entry.',
          children: <Widget>[
            if (events.isEmpty)
              const EmptyNote(
                'The register is empty. Nothing has happened '
                'yet - which is a different thing from nothing being due.',
              ),
            for (final event in events)
              _EntryTile(
                event: event,
                superseded: view.supersededSeqs.contains(event.seq),
              ),
          ],
        ),
      ],
    );
  }
}

class _ExportButton extends StatelessWidget {
  const _ExportButton({required this.label, required this.make});

  final String label;
  final String Function() make;

  @override
  Widget build(BuildContext context) => OutlinedButton.icon(
    onPressed: () async {
      await Clipboard.setData(
        ClipboardData(text: '$exportDisclaimer\n\n${make()}'),
      );
      if (!context.mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('$label copied')));
    },
    icon: const Icon(Icons.table_view_outlined),
    label: Text(label),
  );
}

class _EntryTile extends StatelessWidget {
  const _EntryTile({required this.event, required this.superseded});

  final LedgerEvent event;
  final bool superseded;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final details = (event.fields.keys.toList()..sort())
        .map((key) => '$key: ${event.fields[key]}')
        .join('\n');
    return ListTile(
      contentPadding: EdgeInsets.zero,
      title: Row(
        children: <Widget>[
          Expanded(
            child: Text(
              '${event.seq}. ${event.kind.wire}',
              style: theme.textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.w600,
                decoration: superseded ? TextDecoration.lineThrough : null,
              ),
            ),
          ),
          if (superseded)
            Text(
              'superseded',
              style: theme.textTheme.labelSmall?.copyWith(
                color: theme.colorScheme.error,
              ),
            ),
        ],
      ),
      subtitle: Padding(
        padding: const EdgeInsets.only(top: 4),
        child: Text(
          '$details\nrecorded ${event.recordedAt.toIso8601String()} UTC'
          '\nhash ${event.hash.substring(0, 12)}',
          style: theme.textTheme.bodySmall,
        ),
      ),
      isThreeLine: true,
      trailing: superseded || event.kind == EventKind.correction
          ? null
          : IconButton(
              tooltip: 'Supersede this entry',
              icon: const Icon(Icons.edit_note),
              onPressed: () => showFormSheet<bool>(
                context: context,
                title: 'Correct entry ${event.seq}',
                builder: (_) => CorrectionForm(
                  seq: event.seq,
                  summary: '${event.kind.wire} - $details',
                ),
              ),
            ),
    );
  }
}
