import 'dart:io';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../services/api_service.dart';

class UploadFileDialog extends StatefulWidget {
  const UploadFileDialog({super.key, required this.path});
  final String path;

  @override
  State<UploadFileDialog> createState() => _UploadFileDialogState();
}

class _UploadFileDialogState extends State<UploadFileDialog> {
  File? _selectedFile;
  bool _uploading = false;
  String? _error;

  Future<void> pickFile() async {
    setState(() {
      _error = null;
    });
    try {
      final result = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: [
          'pdf', 'docx', 'txt', 'pptx', 'csv', 'xlsx', 'jpg', 'png'
        ],
        allowMultiple: true,
      );
      if (result != null && result.files.single.path != null) {
        setState(() {
          _selectedFile = File(result.files.single.path!);
        });
      }
    } catch (e) {
      setState(() {
        _error = 'Failed to pick file: $e';
      });
    }
  }

  Future<void> uploadFile() async {
    if (_selectedFile == null) return;

    setState(() {
      _uploading = true;
      _error = null;
    });

    final api = Provider.of<ApiService>(context, listen: false);
    try {
      await api.uploadFile(_selectedFile!, folderPath: widget.path);
      Navigator.of(context).pop(true); // Return success
    } catch (e) {
      setState(() {
        _error = e.toString();
      });
    } finally {
      if (mounted) {
        setState(() {
          _uploading = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text('Upload File'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (_selectedFile != null)
            Text('Selected: ${_selectedFile!.path.split('/').last}'),
          if (_error != null)
            Padding(
              padding: const EdgeInsets.only(top: 8.0),
              child: Text(_error!, style: TextStyle(color: Colors.red)),
            ),
          SizedBox(height: 12),
          ElevatedButton(
            onPressed: _uploading ? null : pickFile,
            child: Text('Pick a File'),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: _uploading ? null : () => Navigator.of(context).pop(false),
          child: Text('Cancel'),
        ),
        ElevatedButton(
          onPressed: (_uploading || _selectedFile == null)
              ? null
              : () => uploadFile(), // Fixed: wrap in closure
          child: _uploading
              ? SizedBox(
                  height: 16,
                  width: 16,
                  child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2),
                )
              : Text('Upload'),
        ),
      ],
    );
  }
}
