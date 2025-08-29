import 'package:flutter/material.dart';
import 'package:webview_flutter/webview_flutter.dart';

class OfficeFileViewer extends StatefulWidget {
  final String fileUrl;
  const OfficeFileViewer({required this.fileUrl, super.key});

  @override
  State<OfficeFileViewer> createState() => _OfficeFileViewerState();
}

class _OfficeFileViewerState extends State<OfficeFileViewer> {
  late final WebViewController _controller;

  @override
  void initState() {
    super.initState();
    final viewerUrl = Uri.encodeFull('https://docs.google.com/gview?url=${widget.fileUrl}&embedded=true');

    _controller = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..loadRequest(Uri.parse(viewerUrl));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Office File Viewer'),
      ),
      body: WebViewWidget(controller: _controller),
    );
  }
}
