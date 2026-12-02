import 'dart:async';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import 'package:get/get.dart';
import 'package:url_launcher/url_launcher.dart';

class WebviewController extends GetxController {
  InAppWebViewController? inAppWebViewController;
  final paymentUrl = ''.obs;
  final title = ''.obs;
  final progress = 0.0.obs;

  final isLoaded = false.obs;

  /// When true, the page closes itself as soon as the payment gateway
  /// redirects to the backend's payment result page, and returns that
  /// result (status, payment_id, ...) to the caller via Get.back(result:).
  bool watchPaymentResult = false;
  bool _resultDelivered = false;

  static const _paymentStatuses = {'success', 'failed', 'cancelled', 'pending'};

  @override
  void onInit() {
    final args = Get.arguments is Map ? Get.arguments as Map : const {};
    paymentUrl.value = args['paymentURL']?.toString() ?? '';
    title.value = args['title']?.toString() ?? '';
    watchPaymentResult = args['watchPaymentResult'] == true;

    super.onInit();
  }

  Future<bool> handleBack() async {
    final webController = inAppWebViewController;
    if (webController != null && await webController.canGoBack()) {
      await webController.goBack();
      return false; // Don't exit the screen
    }
    return true; // Allow screen exit
  }

  void setWebViewController(InAppWebViewController controller) {
    inAppWebViewController = controller;
  }

  /// Decides whether the WebView may load [navigationAction].
  ///
  /// - Payment result redirect → close the page and hand the result back.
  /// - Non-http(s) schemes (bKash/Nagad app links, intent://, tel:, ...) →
  ///   open outside the WebView, which cannot load them.
  Future<NavigationActionPolicy> handleNavigation(
    NavigationAction navigationAction,
  ) async {
    final uri = navigationAction.request.url;
    if (uri == null) return NavigationActionPolicy.ALLOW;

    if (checkPaymentResult(uri)) return NavigationActionPolicy.CANCEL;

    final scheme = uri.scheme.toLowerCase();
    if (scheme == 'http' || scheme == 'https' || scheme == 'about' ||
        scheme == 'data' || scheme == 'javascript' || scheme == 'blob') {
      return NavigationActionPolicy.ALLOW;
    }

    await _openExternally(uri);
    return NavigationActionPolicy.CANCEL;
  }

  /// Returns true (and closes the page) when [uri] is the backend's
  /// payment result redirect, e.g.
  /// `https://<frontend>/payment-success?status=success&payment_id=12&...`.
  bool checkPaymentResult(Uri? uri) {
    if (!watchPaymentResult || _resultDelivered || uri == null) return false;

    final host = uri.host.toLowerCase();
    if (host.endsWith('sslcommerz.com') || host.endsWith('aamarpay.com')) {
      return false;
    }

    final query = uri.queryParameters;
    final status = query['status']?.toLowerCase();
    final hasReference = (query['payment_id'] ?? '').isNotEmpty ||
        (query['merchant_transaction_id'] ?? '').isNotEmpty;
    if (status == null || !_paymentStatuses.contains(status) || !hasReference) {
      return false;
    }

    _resultDelivered = true;
    Get.back(result: Map<String, String>.from(query));
    return true;
  }

  Future<void> _openExternally(Uri uri) async {
    var target = uri;

    // Android intent:// links: prefer the browser fallback URL if one exists,
    // otherwise try the app scheme declared inside the intent.
    if (uri.scheme == 'intent') {
      final raw = uri.toString();
      final fallback = RegExp(r'S\.browser_fallback_url=([^;]+)').firstMatch(raw);
      final scheme = RegExp(r'scheme=([^;]+)').firstMatch(raw);
      if (scheme != null) {
        final rest = raw.substring('intent:'.length).split('#Intent').first;
        target = Uri.parse('${scheme.group(1)}:$rest');
      } else if (fallback != null) {
        target = Uri.parse(Uri.decodeComponent(fallback.group(1)!));
      }
    }

    try {
      final opened =
          await launchUrl(target, mode: LaunchMode.externalApplication);
      if (!opened) {
        Get.snackbar('Payment', 'Could not open ${target.scheme} link');
      }
    } catch (_) {
      Get.snackbar('Payment', 'Could not open ${target.scheme} link');
    }
  }
}
