import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import 'database_service.dart';

class StorageService {
  static final StorageService _instance = StorageService._internal();
  factory StorageService() => _instance;
  StorageService._internal();

  late SharedPreferences _prefs;

  Future<void> init() async {
    _prefs = await SharedPreferences.getInstance();
    await DatabaseService.instance.database;
  }

  // contacts

  // Returns Map of { "UUID" : "Name" }
  Map<String, String> getContacts() {
    String? contactsJson = _prefs.getString('mesh_contacts');
    if (contactsJson == null) return {};
    
    Map<String, dynamic> decoded = jsonDecode(contactsJson);
    return decoded.map((key, value) => MapEntry(key, value.toString()));
  }

  Future<void> saveContact(String uuid, String name) async {
    Map<String, String> contacts = getContacts();
    contacts[uuid] = name;
    await _prefs.setString('mesh_contacts', jsonEncode(contacts));
  }

  Future<void> deleteContact(String uuid) async {
    Map<String, String> contacts = getContacts();
    contacts.remove(uuid);
    await _prefs.setString('mesh_contacts', jsonEncode(contacts));
  }

  // chats

  Future<List<Map<String, dynamic>>> getChatHistory(String contactUuid) async {
    return await DatabaseService.instance.getChatHistory(contactUuid);
  }

  Future<void> saveMessage(String contactUuid, String text, bool isMe, {int? timestamp, int hops = 0, bool isRead = true}) async {
    await DatabaseService.instance.saveMessage(contactUuid, text, isMe, timestamp: timestamp, hops: hops, isRead: isRead);
  }
}
