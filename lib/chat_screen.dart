import 'package:flutter/material.dart';
import 'storage_service.dart';
import 'mesh_network.dart';
import 'database_service.dart';

class ChatScreen extends StatefulWidget {
  final String contactName;
  final String contactId;
  final String myUniqueId;

  const ChatScreen({
    super.key,
    required this.contactName,
    required this.contactId,
    required this.myUniqueId,
  });

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> {
  final TextEditingController _textController = TextEditingController();
  List<Map<String, dynamic>> _messages = [];

  @override
  void initState() {
    super.initState();
    MeshNetworkService.currentActiveChatId = widget.contactId;
    _loadMessages();
    // Listen for new messages globally or poll (in a real app we'd use a stream)
    MeshNetworkService.instance.onMessageReceived = _handleNewMessage;
  }

  @override
  void dispose() {
    if (MeshNetworkService.currentActiveChatId == widget.contactId) {
      MeshNetworkService.currentActiveChatId = null;
    }
    super.dispose();
  }

  void _loadMessages() async {
    await DatabaseService.instance.markMessagesAsRead(widget.contactId);
    final msgs = await StorageService().getChatHistory(widget.contactId);
    if (mounted) {
      setState(() {
        _messages = msgs;
      });
    }
  }

  void _handleNewMessage() {
    if (mounted) {
      _loadMessages();
    }
  }

  void _sendMessage() async {
    String text = _textController.text.trim();
    if (text.isEmpty) return;

    // Save locally
    await StorageService().saveMessage(widget.contactId, text, true);
    _textController.clear();
    _loadMessages();

    // Send via mesh
    MeshNetworkService.instance.sendMeshMessage(
      destId: widget.contactId,
      srcId: widget.myUniqueId,
      text: text,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.contactName),
      ),
      body: Column(
        children: [
          Expanded(
            child: ListView.builder(
              itemCount: _messages.length,
              itemBuilder: (context, index) {
                var msg = _messages[index];
                bool isMe = msg['isMe'] == true;
                int timestamp = msg['timestamp'] ?? 0;
                int hops = msg['hops'] ?? 0;
                String timeStr = "";
                if (timestamp > 0) {
                  final dt = DateTime.fromMillisecondsSinceEpoch(timestamp);
                  timeStr = "${dt.hour.toString().padLeft(2, '0')}:${dt.minute.toString().padLeft(2, '0')}";
                }

                return Align(
                  alignment: isMe ? Alignment.centerRight : Alignment.centerLeft,
                  child: Container(
                    margin: const EdgeInsets.symmetric(vertical: 4, horizontal: 8),
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: isMe ? Colors.deepPurple[100] : Colors.grey[300],
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Column(
                      crossAxisAlignment: isMe ? CrossAxisAlignment.end : CrossAxisAlignment.start,
                      children: [
                        Text(msg['text'] ?? '', style: const TextStyle(fontSize: 16)),
                        const SizedBox(height: 4),
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            if (!isMe && hops >= 0)
                              Text('$hops hop(s) • ', style: const TextStyle(fontSize: 10, color: Colors.black54)),
                            if (timeStr.isNotEmpty)
                              Text(timeStr, style: const TextStyle(fontSize: 10, color: Colors.black54)),
                          ],
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(8.0),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _textController,
                    decoration: const InputDecoration(
                      hintText: 'Type a message...',
                      border: OutlineInputBorder(),
                    ),
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.send, color: Colors.deepPurple),
                  onPressed: _sendMessage,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
