import 'package:flutter/material.dart';
import 'storage_service.dart';
import 'database_service.dart';
import 'chat_screen.dart';
import 'mesh_map_screen.dart';
import 'mesh_network.dart';

class ChatsListScreen extends StatefulWidget {
  final String myUniqueId;
  const ChatsListScreen({super.key, required this.myUniqueId});

  @override
  State<ChatsListScreen> createState() => _ChatsListScreenState();
}

class _ChatsListScreenState extends State<ChatsListScreen> {
  List<Map<String, dynamic>> _sortedContacts = [];

  @override
  void initState() {
    super.initState();
    _loadContacts();
    MeshNetworkService.instance.onMessageReceived = _loadContacts;
  }

  void _loadContacts() async {
    Map<String, String> contactsMap = StorageService().getContacts();
    List<Map<String, dynamic>> temp = [];
    
    for (var entry in contactsMap.entries) {
      String id = entry.key;
      String name = entry.value;
      
      Map<String, dynamic> stats = await DatabaseService.instance.getChatStats(id);
      
      temp.add({
        'id': id,
        'name': name,
        'latestTimestamp': stats['latestTimestamp'],
        'latestText': stats['latestText'],
        'unreadCount': stats['unreadCount'],
      });
    }
    
    // time ke sath sort karna sabse uppar sabse new 
    temp.sort((a, b) => (b['latestTimestamp'] as int).compareTo(a['latestTimestamp'] as int));
    
    if (mounted) {
      setState(() {
        _sortedContacts = temp;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Chats'),
        actions: [
          IconButton(
            icon: const Icon(Icons.hub),
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) => MeshMapScreen(myUniqueId: widget.myUniqueId),
                ),
              );
            },
            tooltip: 'View Mesh Map',
          ),
        ],
      ),
      body: _sortedContacts.isEmpty
          ? const Center(child: Text('Add contacts to start chatting.'))
          : ListView.builder(
              itemCount: _sortedContacts.length,
              itemBuilder: (context, index) {
                var contact = _sortedContacts[index];
                String id = contact['id'];
                String name = contact['name'];
                String latestText = contact['latestText'];
                int unreadCount = contact['unreadCount'];
                
                return ListTile(
                  leading: const CircleAvatar(child: Icon(Icons.chat)),
                  title: Text(name, style: TextStyle(fontWeight: unreadCount > 0 ? FontWeight.bold : FontWeight.normal)),
                  subtitle: Text(
                    latestText.isNotEmpty ? latestText : 'Tap to chat with $id',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(color: unreadCount > 0 ? Colors.black87 : Colors.grey),
                  ),
                  trailing: unreadCount > 0
                    ? Container(
                        padding: const EdgeInsets.all(8),
                        decoration: const BoxDecoration(
                          color: Colors.green,
                          shape: BoxShape.circle,
                        ),
                        child: Text(
                          unreadCount.toString(),
                          style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 12),
                        ),
                      )
                    : null,
                  onTap: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (context) => ChatScreen(
                          contactName: name,
                          contactId: id,
                          myUniqueId: widget.myUniqueId,
                        ),
                      ),
                    ).then((_) => _loadContacts());
                  },
                );
              },
            ),
    );
  }
}
