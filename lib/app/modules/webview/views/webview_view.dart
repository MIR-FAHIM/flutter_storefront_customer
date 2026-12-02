import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';

import '../controllers/webview_controller.dart';

class WebviewView extends GetView<WebviewController> {
  @override
  Widget build(BuildContext context) {
    return WillPopScope(
      onWillPop:
          controller.handleBack, // Use the back handling from the controller
      child: SafeArea(
        top: false,
        child: Scaffold(
          appBar: AppBar(
            title: Obx(
              () => Text(
                controller.title.value.isEmpty
                    ? 'Payment'
                    : controller.title.value,
                style: const TextStyle(color: Colors.black),
              ),
            ),
          ),
          body: Stack(
            children: [
              InAppWebView(
                key: GlobalKey(),
                initialOptions: InAppWebViewGroupOptions(
                  crossPlatform: InAppWebViewOptions(
                    transparentBackground: true,
                    javaScriptEnabled: true,
                    useShouldOverrideUrlLoading: true,
                    javaScriptCanOpenWindowsAutomatically: true,
                  ),
                  android: AndroidInAppWebViewOptions(
                    domStorageEnabled: true,
                    mixedContentMode:
                        AndroidMixedContentMode.MIXED_CONTENT_COMPATIBILITY_MODE,
                  ),
                ),
                initialUrlRequest:
                    URLRequest(url: WebUri(controller.paymentUrl.value)),
                onWebViewCreated: (InAppWebViewController webController) {
                  controller.setWebViewController(
                      webController); // Pass controller instance
                },
                shouldOverrideUrlLoading: (webController, navigationAction) =>
                    controller.handleNavigation(navigationAction),
                // Server-side redirects (302/303) don't always go through
                // shouldOverrideUrlLoading, so check every page start too.
                onLoadStart: (webController, url) {
                  if (controller.checkPaymentResult(url)) {
                    webController.stopLoading();
                  }
                },
                onProgressChanged:
                    (InAppWebViewController webController, int progress) {
                  controller.progress.value = progress / 100; // Update progress
                },
              ),
              Obx(
                () => controller.progress.value < 1
                    ? LinearProgressIndicator(value: controller.progress.value)
                    : SizedBox(),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
