import 'package:flutter/material.dart';

import '../../../domain/models/checkout.dart';
import 'payment_launcher.dart';

/// Demo mode (no backend): stands in for the gateway SDKs with a simple
/// confirm sheet, so the whole checkout can be tried without real payments.
class DemoPaymentLauncher implements PaymentLauncher {
  DemoPaymentLauncher({this.autoApprove = false});

  /// Tests: approve immediately without showing the sheet.
  final bool autoApprove;

  @override
  Future<SdkResult> pay(BuildContext context, SdkPayment payment) => _ask(context, payment.gateway);

  @override
  Future<SdkResult> hosted(BuildContext context, HostedPayment payment) => _ask(context, 'hosted');

  Future<SdkResult> _ask(BuildContext context, String gateway) async {
    if (autoApprove) return const SdkFinished();
    final ok = await showModalBottomSheet<bool>(
      context: context,
      builder: (sheet) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text('Demo payment', style: Theme.of(sheet).textTheme.titleLarge),
            const SizedBox(height: 8),
            Text('In the real app this opens the $gateway payment screen. Nothing is charged in demo mode.'),
            const SizedBox(height: 20),
            FilledButton(onPressed: () => Navigator.pop(sheet, true), child: const Text('Pay (demo)')),
            TextButton(onPressed: () => Navigator.pop(sheet, false), child: const Text('Cancel')),
          ]),
        ),
      ),
    );
    return ok == true ? const SdkFinished() : const SdkCancelled();
  }
}
