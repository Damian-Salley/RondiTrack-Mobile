import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:ronditrack_mobile/app/router.dart';
import 'package:ronditrack_mobile/core/api_failure.dart';
import 'package:ronditrack_mobile/core/money.dart';
import 'package:ronditrack_mobile/core/state_message.dart';
import 'package:ronditrack_mobile/core/view_state.dart';
import 'package:ronditrack_mobile/features/stokvels/presentation/detail_provider.dart';
import 'package:ronditrack_mobile/features/stokvels/stokvel_providers.dart';

class ClosePreviewScreen extends ConsumerStatefulWidget {
  const new({required this.stokvelId, required this.cycleId, super.key});

  final int stokvelId;
  final int cycleId;

  @override
  ConsumerState<ClosePreviewScreen> createState() => _ClosePreviewScreenState();
}

class _ClosePreviewScreenState extends ConsumerState<ClosePreviewScreen> {
  bool _closing = false;

  Future<void> _close(String version) async {
    if (_closing) return;
    setState(() => _closing = true);
    final cycleId = widget.cycleId;
    final stokvelId = widget.stokvelId;
    try {
      await ref.read(closeCycleProvider)(cycleId, version);
      if (!mounted) return;
      ref
        ..invalidate(cycleDetailProvider(stokvelId, cycleId))
        ..invalidate(detailProvider(stokvelId));
      CycleRoute(id: '$stokvelId', cycleId: '$cycleId').go(context);
    } on Object catch (error) {
      if (!mounted) return;
      ref.invalidate(cycleClosePreviewProvider(stokvelId, cycleId));
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            error is ApiFailure ? error.message : 'Please try again.',
          ),
        ),
      );
    } finally {
      if (mounted) setState(() => _closing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final ClosePreviewScreen(:stokvelId, :cycleId) = widget;
    final provider = cycleClosePreviewProvider(stokvelId, cycleId);
    final state = toViewState(ref.watch(provider), isEmpty: (_) => false);
    return Scaffold(
      appBar: AppBar(title: const Text('Close preview')),
      body: switch (state) {
        Loading() => const Center(child: CircularProgressIndicator()),
        Empty() => const StateMessage(message: 'No preview available.'),
        Failure(:final message, :final apiFailure) => StateMessage(
          message: message,
          apiFailure: apiFailure,
          retry: () => ref.invalidate(provider),
        ),
        Data(:final value) => ListView(
          padding: const EdgeInsets.all(20),
          children: [
            Text('As of ${value.date}\nTotal: ${formatCents(value.total)}'),
            FilledButton(
              onPressed: _closing ? null : () => _close(value.version),
              child: Text(_closing ? 'Closing cycle…' : 'Confirm close'),
            ),
          ],
        ),
      },
    );
  }
}
