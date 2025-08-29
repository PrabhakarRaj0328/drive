import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_pdfview/flutter_pdfview.dart';
import 'package:path_provider/path_provider.dart';
import 'package:http/http.dart' as http;
import 'package:photo_view/photo_view.dart';
import 'package:webview_flutter/webview_flutter.dart';

class FileViewerScreen extends StatefulWidget {
  final String fileName;
  final String fileUrl;

  const FileViewerScreen({
    super.key,
    required this.fileName,
    required this.fileUrl,
  });

  @override
  State<FileViewerScreen> createState() => _FileViewerScreenState();
}

class _FileViewerScreenState extends State<FileViewerScreen> {
  String? localPdfPath;
  String? textContent;
  bool loading = true;
  String? error;

  late final WebViewController? _webViewController;
  bool isWebView = false;

  @override
  void initState() {
    super.initState();

    final ext = widget.fileName.split('.').last.toLowerCase();

    if (['docx', 'pptx', 'xlsx'].contains(ext)) {
      // Initialize WebView for Google Docs Viewer
      final encodedUrl =
          Uri.encodeFull('https://docs.google.com/gview?url=${widget.fileUrl}&embedded=true');
      _webViewController = WebViewController()
        ..setJavaScriptMode(JavaScriptMode.unrestricted)
        ..loadRequest(Uri.parse(encodedUrl));
      isWebView = true;
      loading = false; // WebView loads async internally
    } else {
      _webViewController = null;
      _prepareFile();
    }
  }

  Future<void> _prepareFile() async {
    final ext = widget.fileName.split('.').last.toLowerCase();

    setState(() {
      loading = true;
      error = null;
      localPdfPath = null;
      textContent = null;
    });

    try {
      if (ext == 'pdf') {
        await _loadPdf();
      } else if (ext == 'txt' || ext == 'csv') {
        await _loadText();
      } else {
        // Images and others - no pre-download needed
        setState(() {
          loading = false;
        });
      }
    } catch (e) {
      setState(() {
        error = 'Failed to load file: $e';
        loading = false;
      });
    }
  }

  Future<void> _loadPdf() async {
    final response = await http.get(Uri.parse(widget.fileUrl));
    if (response.statusCode == 200) {
      final bytes = response.bodyBytes;
      final dir = await getTemporaryDirectory();

      // Save with original file name to avoid overwrite
      final safeFileName = widget.fileName.replaceAll(RegExp(r'[^\w\.]+'), '_');
      final file = File('${dir.path}/$safeFileName');

      await file.writeAsBytes(bytes, flush: true);
      setState(() {
        localPdfPath = file.path;
        loading = false;
      });
    } else {
      throw 'Error loading PDF: ${response.statusCode}';
    }
  }

  Future<void> _loadText() async {
    final response = await http.get(Uri.parse(widget.fileUrl));
    if (response.statusCode == 200) {
      setState(() {
        textContent = response.body;
        loading = false;
      });
    } else {
      throw 'Error loading text file: ${response.statusCode}';
    }
  }

  Widget _buildViewer() {
    final ext = widget.fileName.split('.').last.toLowerCase();

    if (isWebView && _webViewController != null) {
      return WebViewWidget(controller: _webViewController!);
    }

    if (ext == 'pdf') {
      if (localPdfPath == null) {
        return const Center(child: Text('PDF not loaded'));
      }
      return PDFView(
        filePath: localPdfPath!,
        enableSwipe: true,
        swipeHorizontal: true,
        autoSpacing: false,
        pageFling: false,
      );
    } else if (['jpg', 'jpeg', 'png'].contains(ext)) {
      return PhotoView(imageProvider: NetworkImage(widget.fileUrl));
    } else if (ext == 'txt' || ext == 'csv') {
      if (textContent == null) {
        return const Center(child: Text('Text content not loaded'));
      }
      return SingleChildScrollView(
        padding: const EdgeInsets.all(12),
        child: SelectableText(textContent!),
      );
    } else {
      // Removed external opening button
      return Center(
        child: Text('Preview not supported for .$ext files'),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.fileName),
        actions: [
          if (!loading && error == null)
            IconButton(
              icon: Icon(Icons.refresh),
              tooltip: 'Retry',
              onPressed: _prepareFile,
            )
        ],
      ),
      body: loading
          ? const Center(child: CircularProgressIndicator())
          : error != null
              ? Center(child: Text(error!, style: const TextStyle(color: Colors.red)))
              : _buildViewer(),
    );
  }
}
