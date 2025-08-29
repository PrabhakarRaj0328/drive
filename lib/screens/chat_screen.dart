import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../services/api_service.dart';

class ChatScreen extends StatefulWidget {
  final String contextScope; // 'drive', 'folder', or 'document'
  final String? contextId; // nullable for whole drive

  const ChatScreen({required this.contextScope, this.contextId, super.key});

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> {
  final _controller = TextEditingController();
  final List<Map<String, String>> messages = []; // {role: 'user'/'ai', text: '...'}
  bool isLoading = false;
  String? error;

  void sendMessage() async {
    final text = _controller.text.trim();
    if (text.isEmpty) return;

    setState(() {
      messages.add({'role': 'user', 'text': text});
      isLoading = true;
      error = null;
      _controller.clear();
    });

    final api = Provider.of<ApiService>(context, listen: false);

    try {
      final response = await api.sendChatQuery(text, widget.contextScope, widget.contextId);
      final answer = response['answer'] as String;
      setState(() {
        messages.add({'role': 'ai', 'text': answer});
      });
    } catch (e) {
      setState(() {
        error = "Error: $e";
      });
    } finally {
      setState(() {
        isLoading = false;
      });
    }
  }

  Widget _buildMessageBubble(String text, bool isUser) {
    final alignment = isUser ? Alignment.centerRight : Alignment.centerLeft;
    final color = isUser ? Colors.blue[200] : Colors.grey[300];
    final borderRadius = isUser
        ? BorderRadius.only(
            topLeft: Radius.circular(12), topRight: Radius.circular(12), bottomLeft: Radius.circular(12))
        : BorderRadius.only(
            topLeft: Radius.circular(12), topRight: Radius.circular(12), bottomRight: Radius.circular(12));

    return Align(
      alignment: alignment,
      child: Container(
        margin: EdgeInsets.symmetric(vertical: 4, horizontal: 8),
        padding: EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: color,
          borderRadius: borderRadius,
        ),
        child: Text(text),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text('AI Chat - ${widget.contextScope}'),
      ),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: ListView.builder(
                reverse: true,
                itemCount: messages.length,
                itemBuilder: (_, index) {
                  final reversedIndex = messages.length - 1 - index;
                  final message = messages[reversedIndex];
                  final isUser = message['role'] == 'user';
                  return _buildMessageBubble(message['text']!, isUser);
                },
              ),
            ),
            if (error != null)
              Padding(
                padding: EdgeInsets.all(8),
                child: Text(error!, style: TextStyle(color: Colors.red)),
              ),
            Padding(
              padding: EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _controller,
                      enabled: !isLoading,
                      decoration: InputDecoration(
                        hintText: 'Ask something...',
                        border: OutlineInputBorder(),
                      ),
                      onSubmitted: (_) => sendMessage(),
                    ),
                  ),
                  SizedBox(width: 8),
                  IconButton(
                    icon: isLoading ? CircularProgressIndicator() : Icon(Icons.send),
                    onPressed: isLoading ? null : sendMessage,
                  ),
                ],
              ),
            )
          ],
        ),
      ),
    );
  }
}
