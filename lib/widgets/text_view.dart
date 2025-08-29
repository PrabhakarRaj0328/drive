import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

class TextFileViewer extends StatefulWidget {
  final String fileUrl;
  const TextFileViewer({required this.fileUrl, Key? key}) : super(key: key);

  @override
  _TextFileViewerState createState() => _TextFileViewerState();
}

class _TextFileViewerState extends State<TextFileViewer> {
  String? content;
  bool loading = true;
  String? error;

  @override
  void initState() {
    super.initState();
    _loadTextFile();
  }

  Future<void> _loadTextFile() async {
    try {
      final response = await http.get(Uri.parse(widget.fileUrl));
      if (response.statusCode == 200) {
        setState(() {
          content = response.body;
          loading = false;
        });
      } else {
        setState(() {
          error = 'Failed to load file. Status: ${response.statusCode}';
          loading = false;
        });
      }
    } catch (e) {
      setState(() {
        error = 'Error loading file: $e';
        loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    if (loading) return Center(child: CircularProgressIndicator());
    if (error != null) return Center(child: Text(error!, style: TextStyle(color: Colors.red)));

    return Scaffold(
      appBar: AppBar(title: Text('Text File Viewer')),
      body: SingleChildScrollView(
        padding: EdgeInsets.all(12),
        child: SelectableText(content ?? ''),
      ),
    );
  }
}
