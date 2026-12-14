import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_cashfree_pg_sdk/api/cferrorresponse/cferrorresponse.dart';
import 'package:flutter_cashfree_pg_sdk/api/cfpayment/cfwebcheckoutpayment.dart';
import 'package:flutter_cashfree_pg_sdk/api/cfpaymentgateway/cfpaymentgatewayservice.dart';
import 'package:flutter_cashfree_pg_sdk/api/cfsession/cfsession.dart';
import 'package:flutter_cashfree_pg_sdk/utils/cfenums.dart';
import 'package:flutter_stripe/flutter_stripe.dart';
import 'package:phonepe_payment_sdk/phonepe_payment_sdk.dart';
import 'package:razorpay_flutter/razorpay_flutter.dart';

import '../../../domain/models/checkout.dart';
import 'views/payment_web_view.dart';
import '../../../data/mappers/json.dart';

/// What a payment SDK reported. The app never trusts this on its own: it is
/// always followed by a server-side verify with the gateway.
sealed class SdkResult {
  const SdkResult();
}

/// The SDK finished; [params] are sent to the server verify step.
class SdkFinished extends SdkResult {
  const SdkFinished([this.params = const {}]);
  final Map<String, dynamic> params;
}

class SdkCancelled extends SdkResult {
  const SdkCancelled();
}

class SdkFailed extends SdkResult {
  const SdkFailed(this.message);
  final String message;
}

/// Opens the payment UI for a gateway. [NativePaymentLauncher] uses the real
/// SDKs; tests and demo mode swap in a fake.
abstract class PaymentLauncher {
  Future<SdkResult> pay(BuildContext context, SdkPayment payment);

  /// Fallback: the gateway's hosted page in an in-app browser.
  Future<SdkResult> hosted(BuildContext context, HostedPayment payment);
}

class NativePaymentLauncher implements PaymentLauncher {
  /// iOS URL scheme registered for UPI app returns (PhonePe).
  static const appScheme = 'ecommerceapp';

  @override
  Future<SdkResult> pay(BuildContext context, SdkPayment payment) async {
    final d = payment.data;
    if (payment.gateway == 'paypal') return _paypal(context, d);
    try {
      return switch (payment.gateway) {
        'razorpay' => await _razorpay(d),
        'cashfree' => await _cashfree(d),
        'phonepe' => await _phonepe(d),
        'stripe' => await _stripe(d),
        _ => SdkFailed('${payment.gateway} is not supported in the app yet.'),
      };
    } on Exception catch (e) {
      return SdkFailed('Payment could not be started: $e');
    }
  }

  @override
  Future<SdkResult> hosted(BuildContext context, HostedPayment payment) async {
    final returned = await Navigator.of(context).push<Uri?>(MaterialPageRoute(
      fullscreenDialog: true,
      builder: (_) => PaymentWebView(
        url: payment.url,
        title: 'Secure payment',
        // Let the website's verify route run (it settles the payment), and
        // stop when it lands on success / checkout / home.
        stopWhen: (uri) => payment.returnPaths.any((p) => uri.path == p || (p != '/' && uri.path.startsWith(p))),
      ),
    ));
    if (returned == null) return const SdkCancelled();
    return const SdkFinished();
  }

  Future<SdkResult> _razorpay(Json d) {
    final done = Completer<SdkResult>();
    final razorpay = Razorpay();
    razorpay
      ..on(Razorpay.EVENT_PAYMENT_SUCCESS, (PaymentSuccessResponse r) {
        if (!done.isCompleted) {
          done.complete(SdkFinished({
            'razorpay_order_id': r.orderId,
            'razorpay_payment_id': r.paymentId,
            'razorpay_signature': r.signature,
          }));
        }
      })
      ..on(Razorpay.EVENT_PAYMENT_ERROR, (PaymentFailureResponse r) {
        if (done.isCompleted) return;
        done.complete(r.code == Razorpay.PAYMENT_CANCELLED
            ? const SdkCancelled()
            : SdkFailed(r.message ?? 'Payment failed.'));
      })
      ..on(Razorpay.EVENT_EXTERNAL_WALLET, (ExternalWalletResponse _) {
        if (!done.isCompleted) done.complete(const SdkFinished());
      });

    final prefill = asMap(d['prefill']);
    razorpay.open({
      'key': asString(d['key']),
      'order_id': asString(d['order_id']),
      'amount': asInt(d['amount']),
      'currency': asString(d['currency'], 'INR'),
      'name': asString(d['name']),
      'description': asString(d['description']),
      'prefill': {
        'name': asString(prefill['name']),
        'email': asString(prefill['email']),
        'contact': asString(prefill['contact']),
      },
      'notes': asMap(d['notes']),
      'retry': {'enabled': true, 'max_count': 2},
    });
    return done.future.whenComplete(razorpay.clear);
  }

  Future<SdkResult> _cashfree(Json d) {
    final done = Completer<SdkResult>();
    final service = CFPaymentGatewayService()
      ..setCallback(
        (orderId) {
          if (!done.isCompleted) done.complete(const SdkFinished({'flow': 'popup'}));
        },
        (CFErrorResponse error, String orderId) {
          if (done.isCompleted) return;
          final cancelled = (error.getCode() ?? '').toLowerCase().contains('cancel');
          // A failure report can still race a successful payment: the server
          // check decides, so only a clear cancel skips verification.
          done.complete(cancelled ? const SdkCancelled() : const SdkFinished({'flow': 'popup'}));
        },
      );
    final session = CFSessionBuilder()
        .setEnvironment(asString(d['mode']).toLowerCase().startsWith('prod') ? CFEnvironment.PRODUCTION : CFEnvironment.SANDBOX)
        .setOrderId(asString(d['order_id']))
        .setPaymentSessionId(asString(d['payment_session_id']))
        .build();
    service.doPayment(CFWebCheckoutPaymentBuilder().setSession(session).build());
    return done.future;
  }

  Future<SdkResult> _phonepe(Json d) async {
    final ready = await PhonePePaymentSdk.init(
      asString(d['environment'], 'SANDBOX'),
      asString(d['merchant_id']),
      'app-${asString(d['order_id'])}',
      false,
    );
    if (!ready) return const SdkFailed('PhonePe could not be started.');

    final request = jsonEncode({
      'orderId': asString(d['order_id']),
      'merchantId': asString(d['merchant_id']),
      'token': asString(d['token']),
      'paymentMode': {'type': 'PAY_PAGE'},
    });
    final result = await PhonePePaymentSdk.startTransaction(request, appScheme);
    final status = '${result?['status'] ?? ''}'.toUpperCase();
    return switch (status) {
      'INTERRUPTED' => const SdkCancelled(),
      // SUCCESS or FAILURE: the server asks PhonePe for the real state.
      _ => const SdkFinished(),
    };
  }

  Future<SdkResult> _stripe(Json d) async {
    Stripe.publishableKey = asString(d['publishable_key']);
    await Stripe.instance.applySettings();
    await Stripe.instance.initPaymentSheet(
      paymentSheetParameters: SetupPaymentSheetParameters(
        paymentIntentClientSecret: asString(d['client_secret']),
        merchantDisplayName: asString(d['merchant_name'], 'Store'),
      ),
    );
    try {
      await Stripe.instance.presentPaymentSheet();
      return SdkFinished({'payment_intent': asString(d['payment_intent'])});
    } on StripeException catch (e) {
      if (e.error.code == FailureCode.Canceled) return const SdkCancelled();
      return SdkFailed(e.error.localizedMessage ?? 'Payment failed.');
    }
  }

  /// PayPal: its own approval page in-app; stop at the return URL and hand
  /// PayPal's `token` to the server, which captures the payment.
  Future<SdkResult> _paypal(BuildContext context, Json d) async {
    final returnUrl = Uri.parse(asString(d['return_url']));
    final cancelUrl = Uri.parse(asString(d['cancel_url']));
    final stoppedAt = await Navigator.of(context).push<Uri?>(MaterialPageRoute(
      fullscreenDialog: true,
      builder: (_) => PaymentWebView(
        url: asString(d['approve_url']),
        title: 'PayPal',
        interceptBeforeLoad: true,
        stopWhen: (uri) =>
            (uri.host == returnUrl.host && uri.path == returnUrl.path) ||
            (uri.host == cancelUrl.host && uri.path == cancelUrl.path),
      ),
    ));
    if (stoppedAt == null || stoppedAt.path == cancelUrl.path) return const SdkCancelled();
    final token = stoppedAt.queryParameters['token'];
    return token == null ? const SdkCancelled() : SdkFinished({'token': token, 'PayerID': stoppedAt.queryParameters['PayerID']});
  }
}
