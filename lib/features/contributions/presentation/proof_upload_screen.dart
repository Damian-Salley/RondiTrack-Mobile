import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:ronditrack_mobile/core/api_failure.dart';
import 'package:ronditrack_mobile/core/state_message.dart';
import 'package:ronditrack_mobile/features/contributions/contribution_providers.dart';
import 'package:ronditrack_mobile/features/contributions/domain/payment_intent.dart';

class ProofUploadScreen extends ConsumerStatefulWidget {
  const new({required this.target, super.key});

  final PaymentTarget target;

  @override
  ConsumerState<ProofUploadScreen> createState() => _ProofUploadScreenState();
}

class _ProofUploadScreenState extends ConsumerState<ProofUploadScreen> {
  String? _progress;
  Object? _error;

  Future<void> _choose({required bool camera}) async {
    if (_progress != null) return;
    setState(() {
      _progress = 'Opening photo picker…';
      _error = null;
    });
    try {
      final bytes = await ref.read(proofPickerProvider).pick(camera: camera);
      if (!mounted || bytes == null) return;
      setState(() => _progress = 'Preparing photo…');
      final jpeg = await ref.read(prepareProofProvider)(bytes);
      if (!mounted) return;
      setState(() => _progress = 'Uploading proof…');
      await ref.read(uploadProofProvider)(widget.target, jpeg);
      if (mounted) Navigator.pop(context, true);
    } on Object catch (error) {
      if (mounted) setState(() => _error = error);
    } finally {
      if (mounted) setState(() => _progress = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final error = _error;
    final failure = error == null || error is FormatException
        ? null
        : error is ApiFailure
        ? error
        : const RuleFailure('Could not upload the photo.');
    return Scaffold(
      appBar: AppBar(title: const Text('Upload proof')),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          FilledButton(
            onPressed: _progress == null ? () => _choose(camera: true) : null,
            child: const Text('Take a photo'),
          ),
          OutlinedButton(
            onPressed: _progress == null ? () => _choose(camera: false) : null,
            child: const Text('Choose a photo'),
          ),
          if (_progress case final progress?) ...[
            const LinearProgressIndicator(),
            Text(progress),
          ],
          if (error != null)
            StateMessage(
              message: error is FormatException
                  ? error.message
                  : failure!.message,
              apiFailure: failure,
            ),
        ],
      ),
    );
  }
}
