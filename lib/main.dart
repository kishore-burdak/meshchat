import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';
import 'package:permission_handler/permission_handler.dart';
import 'dart:math';

import 'mesh_network.dart';
import 'storage_service.dart';
import 'contacts_screen.dart';
import 'chats_list_screen.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  
  await StorageService().init();
  final prefs = await SharedPreferences.getInstance();
  
  String? deviceUuid = prefs.getString('device_uuid');
  if (deviceUuid == null) {
    deviceUuid = const Uuid().v4();
    await prefs.setString('device_uuid', deviceUuid);
  }

  String? uniqueId = prefs.getString('unique_id');
  if (uniqueId == null) {
    final rnd = Random.secure();
    String letters = String.fromCharCodes(Iterable.generate(4, (_) => rnd.nextInt(26) + 65));
    String numbers = String.fromCharCodes(Iterable.generate(5, (_) => rnd.nextInt(10) + 48));
    uniqueId = '$letters$numbers';
    await prefs.setString('unique_id', uniqueId);
  }

  runApp(MyApp(uniqueId: uniqueId));
}

class MyApp extends StatelessWidget {
  final String uniqueId;
  
  const MyApp({super.key, required this.uniqueId});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'MeshChat',
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: Colors.deepPurple,
          brightness: Brightness.light,
        ),
        useMaterial3: true,
      ),
      home: MainScreen(uniqueId: uniqueId),
    );
  }
}

class MainScreen extends StatefulWidget {
  final String uniqueId;
  const MainScreen({super.key, required this.uniqueId});

  @override
  State<MainScreen> createState() => _MainScreenState();
}

class _MainScreenState extends State<MainScreen> {
  int _currentIndex = 0;
  
  @override
  void initState() {
    super.initState();
    // Initialize the MeshNetworkService singleton
    MeshNetworkService.instance.init(
      uniqueId: widget.uniqueId,
      onDeviceConnected: (id, name) {
        if (mounted) setState(() {});
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Connected to $name')),
        );
      },
      onDeviceDisconnected: (id) {
        if (mounted) setState(() {});
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Disconnected from device')),
        );
      },
    );
    
    _initializeNetwork();
  }
  
  Future<void> _initializeNetwork() async {
    await MeshNetworkService.instance.startMesh();
    _checkLocationService();
  }
  
  Future<void> _checkLocationService() async {
    ServiceStatus status = await Permission.location.serviceStatus;
    if (status == ServiceStatus.disabled && mounted) {
      showDialog(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Location Services Disabled'),
          content: const Text('Android requires Location (GPS) to be turned ON for offline Bluetooth/Wi-Fi scanning to work.\n\nPlease enable it in your device settings.'),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('OK'),
            ),
          ],
        ),
      );
    }
  }

  @override
  void dispose() {
    MeshNetworkService.instance.stopAll();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // Network Tab
    Widget networkTab = Stack(
      children: [
        Column(
          children: [
            const SizedBox(height: 80),
            const Text('Connected Devices:', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
            const SizedBox(height: 16),
            Expanded(
              child: MeshNetworkService.instance.connectedDevices.isEmpty
                  ? Center(
                      child: Text(
                        'Scanning for nearby devices...',
                        style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                          color: Colors.grey,
                        ),
                      ),
                    )
                  : ListView.builder(
                      itemCount: MeshNetworkService.instance.connectedDevices.length,
                      itemBuilder: (context, index) {
                        String id = MeshNetworkService.instance.connectedDevices.keys.elementAt(index);
                        String name = MeshNetworkService.instance.connectedDevices[id]!;
                        return ListTile(
                          leading: const CircleAvatar(child: Icon(Icons.smartphone)),
                          title: Text(name),
                          subtitle: Text('ID: $id'),
                          trailing: const Icon(Icons.check_circle, color: Colors.green),
                        );
                      },
                    ),
            ),
          ],
        ),
        Positioned(
          top: 16,
          left: 16,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(
              color: Theme.of(context).colorScheme.primaryContainer,
              borderRadius: BorderRadius.circular(8),
              boxShadow: const [BoxShadow(color: Colors.black12, blurRadius: 4, offset: Offset(0, 2))],
            ),
            child: Text(
              'ID: ${widget.uniqueId}',
              style: TextStyle(
                fontWeight: FontWeight.bold,
                color: Theme.of(context).colorScheme.onPrimaryContainer,
                letterSpacing: 1.5,
              ),
            ),
          ),
        ),
      ],
    );

    final List<Widget> pages = [
      networkTab,
      ChatsListScreen(myUniqueId: widget.uniqueId),
      const ContactsScreen(),
    ];

    return Scaffold(
      body: SafeArea(child: pages[_currentIndex]),
      bottomNavigationBar: BottomNavigationBar(
        currentIndex: _currentIndex,
        onTap: (index) {
          setState(() {
            _currentIndex = index;
          });
        },
        items: const [
          BottomNavigationBarItem(icon: Icon(Icons.wifi), label: 'Network'),
          BottomNavigationBarItem(icon: Icon(Icons.chat), label: 'Chats'),
          BottomNavigationBarItem(icon: Icon(Icons.contacts), label: 'Contacts'),
        ],
      ),
    );
  }
}
