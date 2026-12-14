import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:webview_flutter/webview_flutter.dart';

/// In-app browser for a payment page (PayPal approval, or a gateway's hosted
/// page as fallback). Pops with the [Uri] where [stopWhen] matched, or null
/// if the shopper closed it. UPI and wallet app links open the real apps.
class PaymentWebView extends StatefulWidget {
  const PaymentWebView({
    super.key,
    required this.url,
    required this.stopWhen,
    this.title = 'Payment',
    this.interceptBeforeLoad = false,
  });

  final String url;
  final bool Function(Uri uri) stopWhen;
  final String title;

  /// True: stop before the matching page loads (PayPal: the server, not the
  /// page, must run the capture). False: let it load first (hosted pages
  /// whose return page settles the payment).
  final bool interceptBeforeLoad;

  @override
  State<PaymentWebView> createState() => _PaymentWebViewState();
}

class _PaymentWebViewState extends State<PaymentWebView> {
  late final WebViewController _controller;
  int _progress = 0;
  bool _done = false;

  @override
  void initState() {
    super.initState();
    _controller = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setNavigationDelegate(NavigationDelegate(
        onProgress: (p) => mounted ? setState(() => _progress = p) : null,
        onNavigationRequest: (request) {
          final uri = Uri.tryParse(request.url);
          if (uri == null) return NavigationDecision.prevent;
          if (!uri.isScheme('http') && !uri.isScheme('https')) {
            // upi://, intent://, phonepe://, gpay:// ... open the payment app.
            launchUrl(uri, mode: LaunchMode.externalApplication);
            return NavigationDecision.prevent;
          }
          if (widget.interceptBeforeLoad && widget.stopWhen(uri)) {
            _finish(uri);
            return NavigationDecision.prevent;
          }
          return NavigationDecision.navigate;
        },
        onPageFinished: (url) {
          final uri = Uri.tryParse(url);
          if (!widget.interceptBeforeLoad && uri != null && widget.stopWhen(uri)) _finish(uri);
        },
      ))
      ..loadRequest(Uri.parse(widget.url));
  }

  void _finish(Uri uri) {
    if (_done || !mounted) return;
    _done = true;
    Navigator.of(context).pop(uri);
  }

  Future<void> _confirmClose() async {
    final leave = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Cancel payment?'),
        content: const Text('If you already paid, we will confirm it automatically.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Continue paying')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Cancel')),
        ],
      ),
    );
    if (leave == true && mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _confirmClose();
      },
      child: Scaffold(
        appBar: AppBar(
          title: Row(children: [
            const Icon(Icons.lock_outline, size: 18),
            const SizedBox(width: 8),
            Text(widget.title),
          ]),
          leading: IconButton(tooltip: 'Close', icon: const Icon(Icons.close), onPressed: _confirmClose),
          bottom: _progress < 100
              ? PreferredSize(preferredSize: const Size.fromHeight(2), child: LinearProgressIndicator(value: _progress / 100, minHeight: 2))
              : null,
        ),
        body: WebViewWidget(controller: _controller),
      ),
    );
  }
}
