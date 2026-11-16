import 'dart:io';
import 'dart:convert';
import 'dart:typed_data';
import 'dart:collection';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'database_service.dart';
import 'package:nearby_connections/nearby_connections.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:nsd/nsd.dart' as nsd;
import 'package:encrypt/encrypt.dart' as enc;
import 'package:crypto/crypto.dart' as crypto;
import 'package:uuid/uuid.dart';
import 'storage_service.dart';

class MeshNetworkService {
  static final MeshNetworkService instance = MeshNetworkService._internal();
  MeshNetworkService._internal();

  final Strategy strategy = Strategy.P2P_CLUSTER;
  final String serviceId = "com.meshchat.network";
  final String mDnsServiceType = '_meshchat._tcp';
  
  static String? currentActiveChatId;
  final FlutterLocalNotificationsPlugin flutterLocalNotificationsPlugin = FlutterLocalNotificationsPlugin();
  
  late String _myUniqueId;
  Function(String endpointId, String endpointName)? _onDeviceConnected;
  Function(String endpointId)? _onDeviceDisconnected;
  Function()? onMessageReceived;

  nsd.Registration? _mDnsRegistration;
  nsd.Discovery? _mDnsDiscovery;

  int _msgCounter = 0;

  
  final Map<String, String> connectedDevices = {};
  
  // endpoint retry connect ke 
  final Set<String> _connectingDevices = {};
  
  // Track discovered endpoints for automatic reconnects
  final Map<String, String> _discoveredEndpoints = {};
  
  // infinite rroute hatana 
  final Set<String> _processedMessages = {};
  
  // global connects ki konsa kis se conneccted hai aabhi 
  final Map<String, List<String>> meshTopology = {};
  
  Function()? onTopologyChanged;

  void init({
    required String uniqueId,
    Function(String, String)? onDeviceConnected,
    Function(String)? onDeviceDisconnected,
  }) {
    _myUniqueId = uniqueId;
    _onDeviceConnected = onDeviceConnected;
    _onDeviceDisconnected = onDeviceDisconnected;
    _initNotifications();
  }

  void _initNotifications() async {
    const AndroidInitializationSettings initializationSettingsAndroid =
        AndroidInitializationSettings('@mipmap/ic_launcher');
    const InitializationSettings initializationSettings =
        InitializationSettings(android: initializationSettingsAndroid);
    await flutterLocalNotificationsPlugin.initialize(
        settings: initializationSettings);
  }

  Future<void> _showNotification(String title, String body) async {
    const AndroidNotificationDetails androidPlatformChannelSpecifics =
        AndroidNotificationDetails(
            'meshchat_channel_id', 'MeshChat Messages',
            importance: Importance.max,
            priority: Priority.high,
            showWhen: true);
    const NotificationDetails platformChannelSpecifics =
        NotificationDetails(android: androidPlatformChannelSpecifics);
    await flutterLocalNotificationsPlugin.show(
        id: 0, title: title, body: body, notificationDetails: platformChannelSpecifics);
  }

  Future<void> _requestPermissions() async {
    if (Platform.isAndroid) {
      await [
        Permission.location,
        Permission.bluetooth,
        Permission.bluetoothAdvertise,
        Permission.bluetoothConnect,
        Permission.bluetoothScan,
        Permission.nearbyWifiDevices,
      ].request();
    }
  }

  Future<void> startMesh() async {
    await _requestPermissions();
    _startAdvertising(_myUniqueId);
    _startDiscovery(_myUniqueId);
    _startMdns(_myUniqueId);
  }

  // encrypting crrypto 

  // sha256 se 9 digit uuid se enc 
  enc.Key _getKeyForId(String id) {
    final bytes = utf8.encode(id.trim().toUpperCase());
    final digest = crypto.sha256.convert(bytes);
    return enc.Key(Uint8List.fromList(digest.bytes));
  }

  String _encrypt(String text, String destId) {
    final key = _getKeyForId(destId);
    final iv = enc.IV.fromSecureRandom(16); // True random IV
    // Using SIC (CTR) mode which acts as a stream cipher and does not require padding
    final encrypter = enc.Encrypter(enc.AES(key, mode: enc.AESMode.sic));
    final encrypted = encrypter.encrypt(text, iv: iv);
    
    // Combine IV (16 bytes) and Ciphertext into one byte array, then Base64 encode
    final combinedBytes = Uint8List.fromList([...iv.bytes, ...encrypted.bytes]);
    return base64Encode(combinedBytes);
  }

  String _decrypt(String base64Text, String destId) {
    try {
      final key = _getKeyForId(destId);
      final bytes = base64Decode(base64Text);
      
      if (bytes.length < 16) return "ERROR: Payload too short";
      
      // Extract the 16-byte IV from the front
      final iv = enc.IV(bytes.sublist(0, 16));
      final cipherText = enc.Encrypted(bytes.sublist(16));
      
      final encrypter = enc.Encrypter(enc.AES(key, mode: enc.AESMode.sic));
      return encrypter.decrypt(cipherText, iv: iv);
    } catch (e) {
      return "ERROR: Could not decrypt ($e)";
    }
  }

  //  MESSAGING LOGIC 

  void sendMeshMessage({required String destId, required String srcId, required String text}) {
    final msgId = "${const Uuid().v4()}_${_msgCounter++}";
    final encryptedText = _encrypt(text, destId);

    final payloadMap = {
      'msg_id': msgId,
      'type': 'chat',
      'dest': destId,
      'src': srcId,
      'data': encryptedText,
      'timestamp': DateTime.now().millisecondsSinceEpoch,
      'hops': 0,
    };

    final jsonStr = jsonEncode(payloadMap);
    _processedMessages.add(msgId); 
    
    _epidemicGossipForward(msgId, jsonStr);
  }

  Future<void> _epidemicGossipForward(String msgId, String jsonStr, {String? excludeEndpointId}) async {
    // Save to relay pool persistently
    await DatabaseService.instance.saveRelayPayload(msgId, jsonStr);

    final bytes = Uint8List.fromList(utf8.encode(jsonStr));
    
    // Pick up to 5 connected devices (random)
    List<String> candidates = connectedDevices.keys
        .where((id) => id != excludeEndpointId && !id.startsWith('mdns_'))
        .toList();
    
    candidates.shuffle();
    final toSend = candidates.take(5).toList();

    for (String endpoint in toSend) {
      Nearby().sendBytesPayload(endpoint, bytes);
      if (kDebugMode) print("Epidemic Gossip: Forwarded $msgId to ${connectedDevices[endpoint]}");
    }
  }

  Future<void> _syncRelayPool(String endpointId) async {
    if (endpointId.startsWith('mdns_')) return;

    await DatabaseService.instance.cleanupExpiredRelayPayloads();
    List<String> activePayloads = await DatabaseService.instance.getActiveRelayPayloads();
    if (activePayloads.isEmpty) return;

    if (kDebugMode) print("Syncing ${activePayloads.length} relay payloads to new connection $endpointId");
    
    for (String payloadJson in activePayloads) {
       final bytes = Uint8List.fromList(utf8.encode(payloadJson));
       Nearby().sendBytesPayload(endpointId, bytes);
    }
  }

  void broadcastTopology() {
    final msgId = const Uuid().v4();
    final connections = connectedDevices.values.map((v) => v.replaceAll(' [WIFI]', '')).toList();
    
    meshTopology[_myUniqueId] = connections;
    if (onTopologyChanged != null) onTopologyChanged!();

    final payloadMap = {
      'msg_id': msgId,
      'type': 'topology',
      'src': _myUniqueId,
      'connections': connections,
      'timestamp': DateTime.now().millisecondsSinceEpoch,
      'hops': 0,
    };

    final jsonStr = jsonEncode(payloadMap);
    _processedMessages.add(msgId);
    _broadcastToAll(jsonStr);
  }

  void _broadcastToAll(String jsonStr, {String? excludeEndpointId}) {
    final bytes = Uint8List.fromList(utf8.encode(jsonStr));
    
    for (String endpoint in connectedDevices.keys) {
      if (endpoint != excludeEndpointId) {
        if (!endpoint.startsWith('mdns_')) {
          Nearby().sendBytesPayload(endpoint, bytes);
        }
      }
    }
  }

  int _getHopCount(String targetId) {
    if (targetId == _myUniqueId) return 0;
    
    Queue<List<String>> queue = Queue();
    Set<String> visited = {_myUniqueId};
    queue.add([_myUniqueId]);
    
    while (queue.isNotEmpty) {
      List<String> path = queue.removeFirst();
      String current = path.last;
      
      if (current == targetId) return path.length - 1;
      
      List<String>? neighbors = meshTopology[current];
      if (neighbors != null) {
        for (String neighbor in neighbors) {
          if (!visited.contains(neighbor)) {
            visited.add(neighbor);
            queue.add([...path, neighbor]);
          }
        }
      }
    }
    return 9999;
  }

  void _handleIncomingPayload(String endpointId, Payload payload) async {
    if (payload.type == PayloadType.BYTES) {
      try {
        final jsonStr = utf8.decode(payload.bytes!);
        final Map<String, dynamic> data = jsonDecode(jsonStr);

        final msgId = data['msg_id'];
        if (_processedMessages.contains(msgId)) return; // Already seen, drop it
        _processedMessages.add(msgId);

        final destId = data['dest'];
        final srcId = data['src'];
        final timestamp = data['timestamp'] ?? DateTime.now().millisecondsSinceEpoch;
        final hops = (data['hops'] ?? 0) as int;
        final type = data['type'] ?? 'chat';

        if (type == 'topology') {
          final connections = List<String>.from(data['connections']);
          meshTopology[srcId] = connections;
          if (onTopologyChanged != null) onTopologyChanged!();

          if (hops < 10) {
            data['hops'] = hops + 1;
            _broadcastToAll(jsonEncode(data), excludeEndpointId: endpointId);
          }
          return;
        }

        // --- EPIDEMIC ROUTING LOGIC (For Chat Messages) ---
        bool hasPayload = await DatabaseService.instance.hasRelayPayload(msgId);
        if (hasPayload) {
          if (kDebugMode) print("Epidemic routing: Dropped duplicate message $msgId");
          return;
        }

        final encryptedText = data['data'];

        if (destId == _myUniqueId) {
          // It's for me! Decrypt it.
          String plainText = _decrypt(encryptedText, destId);
          bool isRead = (srcId == currentActiveChatId);

          await StorageService().saveMessage(
            srcId, 
            plainText, 
            false, 
            timestamp: timestamp, 
            hops: hops,
            isRead: isRead,
          );
          
          // addd contacts 
          Map<String, String> contacts = StorageService().getContacts();
          String senderName = contacts[srcId] ?? 'Unknown ($srcId)';
          if (!contacts.containsKey(srcId)) {
            await StorageService().saveContact(srcId, senderName);
          }
          
          if (!isRead) {
             _showNotification(senderName, plainText);
          }

          if (onMessageReceived != null) {
            onMessageReceived!();
          }
        }
        
        // forward
        if (hops < 20) {
          data['hops'] = hops + 1;
          await _epidemicGossipForward(msgId, jsonEncode(data), excludeEndpointId: endpointId);
        }
      } catch (e) {
        if (kDebugMode) print("Error parsing payload: $e");
      }
    }
  }

  // pass ke connectsions

  Future<void> _startAdvertising(String uniqueId) async {
    try {
      await Nearby().startAdvertising(
        uniqueId,
        strategy,
        onConnectionInitiated: (String id, ConnectionInfo info) async {
          String remoteUniqueId = info.endpointName;
          int hopCount = _getHopCount(remoteUniqueId);
          
          if (connectedDevices.length >= 3 || hopCount <= 3) {
            if (kDebugMode) print("Rejecting $remoteUniqueId: Connections=${connectedDevices.length}, Hops=$hopCount");
            await Nearby().rejectConnection(id);
            return;
          }

          await Nearby().acceptConnection(
            id,
            onPayLoadRecieved: (endpointId, payload) => _handleIncomingPayload(endpointId, payload),
            onPayloadTransferUpdate: (endpointId, payloadTransferUpdate) {},
          );
        },
        onConnectionResult: (String id, Status status) {
          _connectingDevices.remove(id);
          if (status == Status.CONNECTED) {
            if (connectedDevices.length >= 3) {
              Nearby().disconnectFromEndpoint(id);
              return;
            }
            String name = _discoveredEndpoints[id] ?? "Device $id";
            connectedDevices[id] = name;
            broadcastTopology();
            if (_onDeviceConnected != null) _onDeviceConnected!(id, name);
            _syncRelayPool(id);
          }
        },
        onDisconnected: (String id) {
          String? name = connectedDevices[id];
          connectedDevices.remove(id);
          _connectingDevices.remove(id);
          broadcastTopology();
          if (_onDeviceDisconnected != null) _onDeviceDisconnected!(id);
          
          if (_discoveredEndpoints.containsKey(id) && name != null) {
             Future.delayed(const Duration(seconds: 2), () {
               if (_discoveredEndpoints.containsKey(id)) {
                  _connectToEndpoint(id, name, delayMs: 1000);
               }
             });
          }
        },
        serviceId: serviceId,
      );
    } catch (e) {
      if (kDebugMode) print("Advertising error: $e");
    }
  }

  Future<void> _connectToEndpoint(String endpointId, String endpointName, {int delayMs = 0}) async {
    if (connectedDevices.containsKey(endpointId) || _connectingDevices.contains(endpointId)) return;
    
    if (connectedDevices.length >= 3) return; // Constraint check before dialing
    if (_getHopCount(endpointName) <= 3) return; // Prevent loop dialing
    
    _connectingDevices.add(endpointId);

    if (delayMs > 0) {
      await Future.delayed(Duration(milliseconds: delayMs));
      // Re-check after delay
      if (connectedDevices.containsKey(endpointId) || !_discoveredEndpoints.containsKey(endpointId)) {
        _connectingDevices.remove(endpointId);
        return;
      }
      if (connectedDevices.length >= 3 || _getHopCount(endpointName) <= 3) {
        _connectingDevices.remove(endpointId);
        return;
      }
    }

    int retries = 0;
    bool success = false;
    
    while (retries < 3 && !success) {
      try {
        await Nearby().requestConnection(
          _myUniqueId,
          endpointId,
          onConnectionInitiated: (id, info) async {
            String remoteUniqueId = info.endpointName;
            int hopCount = _getHopCount(remoteUniqueId);
            
            if (connectedDevices.length >= 3 || hopCount <= 3) {
              if (kDebugMode) print("Rejecting (outgoing) $remoteUniqueId: Connections=${connectedDevices.length}, Hops=$hopCount");
              await Nearby().rejectConnection(id);
              return;
            }

            await Nearby().acceptConnection(
              id,
              onPayLoadRecieved: (endpointId, payload) => _handleIncomingPayload(endpointId, payload),
              onPayloadTransferUpdate: (endpointId, payloadTransferUpdate) {},
            );
          },
          onConnectionResult: (id, status) {
            _connectingDevices.remove(id);
            if (status == Status.CONNECTED) {
              if (connectedDevices.length >= 3) {
                 Nearby().disconnectFromEndpoint(id);
                 return;
              }
              connectedDevices[id] = endpointName;
              broadcastTopology();
              if (_onDeviceConnected != null) _onDeviceConnected!(id, endpointName);
              _syncRelayPool(id);
            } else {
               // Reconnect after failure if still discovered
               if (_discoveredEndpoints.containsKey(id)) {
                  Future.delayed(const Duration(seconds: 3), () {
                     if (_discoveredEndpoints.containsKey(id)) {
                       _connectToEndpoint(id, endpointName, delayMs: 1000);
                     }
                  });
               }
            }
          },
          onDisconnected: (id) {
            String name = connectedDevices[id] ?? endpointName;
            connectedDevices.remove(id);
            _connectingDevices.remove(id);
            broadcastTopology();
            if (_onDeviceDisconnected != null) _onDeviceDisconnected!(id);
            
            if (_discoveredEndpoints.containsKey(id)) {
               Future.delayed(const Duration(seconds: 2), () {
                 if (_discoveredEndpoints.containsKey(id)) {
                    _connectToEndpoint(id, name, delayMs: 1000);
                 }
               });
            }
          },
        );
        success = true;
      } catch (e) {
        retries++;
        if (e.toString().contains('8003') || e.toString().contains('8012') || e.toString().contains('already connected')) {
           success = true;
        } else {
           await Future.delayed(Duration(milliseconds: 1000 + retries * 500)); 
        }
      }
    }
    
    if (!success) {
      _connectingDevices.remove(endpointId);
      if (_discoveredEndpoints.containsKey(endpointId)) {
         Future.delayed(const Duration(seconds: 5), () {
            if (_discoveredEndpoints.containsKey(endpointId)) {
               _connectToEndpoint(endpointId, endpointName, delayMs: 0);
            }
         });
      }
    }
  }

  Future<void> _startDiscovery(String uniqueId) async {
    try {
      await Nearby().startDiscovery(
        uniqueId,
        strategy,
        onEndpointFound: (String id, String name, String serviceId) async {
          _discoveredEndpoints[id] = name;
          // Collision avoidance: 
          // If our ID > their ID, wait 2 seconds before connecting.
          int delayMs = _myUniqueId.compareTo(name) > 0 ? 2000 : 0;
          _connectToEndpoint(id, name, delayMs: delayMs);
        },
        onEndpointLost: (String? id) {
          if (id != null) {
             _discoveredEndpoints.remove(id);
             _connectingDevices.remove(id);
          }
        },
        serviceId: serviceId,
      );
    } catch (e) {
      if (kDebugMode) print("Discovery error: $e");
    }
  }

  

  Future<void> _startMdns(String uniqueId) async {
    try {
      _mDnsRegistration = await nsd.register(nsd.Service(name: uniqueId, type: mDnsServiceType, port: 56324));
      _mDnsDiscovery = await nsd.startDiscovery(mDnsServiceType);
      _mDnsDiscovery!.addListener(() {
        for (nsd.Service service in _mDnsDiscovery!.services) {
          if (service.name != null && service.name != uniqueId) {
            String foundId = service.name!;
            String mdnsId = "mdns_$foundId";
            if (!connectedDevices.containsKey(mdnsId)) {
              connectedDevices[mdnsId] = "$foundId [WIFI]";
              broadcastTopology();
              if (_onDeviceConnected != null) _onDeviceConnected!(mdnsId, "$foundId [WIFI]");
            }
          }
        }
      });
    } catch (e) {
      if (kDebugMode) print("mDNS error: $e");
    }
  }
  
  Future<void> stopAll() async {
    await Nearby().stopAdvertising();
    await Nearby().stopDiscovery();
    await Nearby().stopAllEndpoints();
    
    connectedDevices.clear();
    _connectingDevices.clear();
    _discoveredEndpoints.clear();
    meshTopology.clear();
    
    if (_mDnsRegistration != null) await nsd.unregister(_mDnsRegistration!);
    if (_mDnsDiscovery != null) await nsd.stopDiscovery(_mDnsDiscovery!);
  }
}
