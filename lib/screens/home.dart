import 'dart:io';

import 'package:drive/screens/file_view.dart';
import 'package:drive/widgets/upload.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:logger/logger.dart';
import 'package:provider/provider.dart';
import '../services/api_service.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  List<dynamic> files = [];
  List<dynamic> folders = [];
  bool loading = true;
  String? error;
  Logger logger = Logger();
  String currentFolder = "/";

  @override
  void initState() {
    super.initState();
    fetchAll();
  }

  String getFileUrl(String relativeUrl) {
    if (relativeUrl.startsWith('/')) {
      return 'http://192.168.1.100:8000$relativeUrl';
    }
    return 'http://192.168.1.100:8000/$relativeUrl';
  }

  Future<void> fetchAll() async {
    setState(() {
      loading = true;
      error = null;
    });

    final api = Provider.of<ApiService>(context, listen: false);

    try {
      // Assuming your backend accepts folder path filters via these methods; modify if needed
      final fetchedFolders = await api.getFolders(); // Optionally filter by currentFolder
      final fetchedFiles = await api.getFiles();     // Optionally filter by currentFolder

      logger.i('Fetched folders: $fetchedFolders');
      logger.i('Fetched files: $fetchedFiles');

      // Exclude root folder "/" from list
      final filteredFolders = fetchedFolders.where((f) => f != "/").toList();

      // If backend does not filter by currentFolder, you may want to filter files here matching currentFolder path prefix.

      setState(() {
        folders = filteredFolders;
        files = fetchedFiles;
      });
    } catch (e) {
      setState(() {
        error = 'Failed to fetch files/folders: $e';
      });
    } finally {
      setState(() {
        loading = false;
      });
    }
  }

  Future<bool> _showConfirmDialog(BuildContext context, String message) async {
    return (await showDialog<bool>(
          context: context,
          builder: (context) => AlertDialog(
            content: Text(message),
            actions: [
              TextButton(
                  onPressed: () => Navigator.pop(context, false),
                  child: Text('Cancel')),
              TextButton(
                  onPressed: () => Navigator.pop(context, true),
                  child: Text('Delete')),
            ],
          ),
        )) ??
        false;
  }

  Widget _buildFolderTile(dynamic folder) {
    // folder is expected to be a string path here
    final folderPath = folder is String ? folder : folder['path'] ?? "Unknown Folder";

    return ListTile(
      leading: Icon(Icons.folder),
      title: Text(folderPath),
      trailing: folderPath == "/"
          ? null // Do not allow deleting root folder
          : IconButton(
              icon: Icon(Icons.delete),
              onPressed: () async {
                final confirmed = await _showConfirmDialog(context, 'Delete this folder?');
                if (confirmed) {
                  final api = Provider.of<ApiService>(context, listen: false);
                  await api.deleteFolder(folderPath);
                  await fetchAll();

                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text('Folder deleted')),
                  );
                }
              },
            ),
      onTap: () async {
        setState(() => loading = true); // show loading while fetching
        setState(() {
          currentFolder = folderPath;
        });
        await fetchAll();
      },
    );
  }

  Widget _buildFileTile(dynamic file) {
    return ListTile(
      leading: Icon(_getFileIcon(file['file_extension'] ?? '')),
      title: Text(file['original_filename'] ?? 'Unnamed File'),
      subtitle: Text('Type: ${file['mime_type'] ?? 'Unknown'}'),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          IconButton(
            icon: Icon(Icons.delete),
            onPressed: () async {
              final confirmed = await _showConfirmDialog(context, 'Delete this file?');
              if (confirmed) {
                final api = Provider.of<ApiService>(context, listen: false);
                await api.deleteFile(file['id'].toString());
                await fetchAll();

                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text('File deleted')),
                );
              }
            },
          ),
          Icon(Icons.chevron_right),
        ],
      ),
      onTap: () {
        final fileName = file['original_filename'] ?? 'Unnamed File';
        final fileUrl = getFileUrl(file['download_url'] ?? '');

        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => FileViewerScreen(fileName: fileName, fileUrl: fileUrl),
          ),
        );
      },
    );
  }

  IconData _getFileIcon(String fileType) {
    switch (fileType.toLowerCase()) {
      case '.pdf':
        return Icons.picture_as_pdf;
      case '.docx':
      case '.doc':
        return Icons.description;
      case '.txt':
        return Icons.note;
      case '.pptx':
        return Icons.slideshow;
      case '.csv':
      case '.xlsx':
        return Icons.table_chart;
      case '.jpg':
      case '.jpeg':
      case '.png':
        return Icons.image;
      default:
        return Icons.insert_drive_file;
    }
  }

  Future<void> uploadMultipleFiles(String folderPath) async {
    final result = await FilePicker.platform.pickFiles(
      allowMultiple: true,
      type: FileType.custom,
      allowedExtensions: [
        'pdf',
        'docx',
        'txt',
        'pptx',
        'csv',
        'xlsx',
        'jpg',
        'jpeg',
        'png',
      ],
    );

    if (result == null || result.files.isEmpty) return; // user canceled

    final api = Provider.of<ApiService>(context, listen: false);

    for (final pickedFile in result.files) {
      if (pickedFile.path == null) continue;
      final file = File(pickedFile.path!);
      try {
        await api.uploadFile(file, folderPath: folderPath);
      } catch (e) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to upload ${file.path.split('/').last}: $e')),
        );
      }
    }

    await fetchAll();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text('TheDrive - Your Files'),
        actions: [
          IconButton(
            icon: Icon(Icons.upload_file),
            tooltip: 'Upload Files',
            onPressed: () async => uploadMultipleFiles(currentFolder),
          ),
          IconButton(icon: Icon(Icons.refresh), tooltip: 'Refresh', onPressed: fetchAll),
        ],
      ),
      body: loading
          ? Center(child: CircularProgressIndicator())
          : error != null
              ? Center(child: Text(error!, style: TextStyle(color: Colors.red)))
              : (folders.isEmpty && files.isEmpty)
                  ? Center(child: Text('No files or folders found. Upload or create one!'))
                  : RefreshIndicator(
                      onRefresh: fetchAll,
                      child: ListView(
                        children: [
                          ...folders.map(_buildFolderTile),
                          Divider(),
                          ...files.map(_buildFileTile)
                        ],
                      ),
                    ),
      floatingActionButton: FloatingActionButton(
        tooltip: 'Upload File',
        onPressed: () async {
          final success = await showDialog<bool>(
            context: context,
            builder: (_) => UploadFileDialog(path: currentFolder),
          );
          if (success == true) {
            await fetchAll();
          }
        },
        child: Icon(Icons.upload_file),
      ),
    );
  }
}
