import 'package:encrypt/encrypt.dart' as enc;

void main() {
  String id = "ABCD12345";
  String text = "Hello world";
  
  String paddedId = id.trim().toUpperCase().padRight(32, '0');
  var key = enc.Key.fromUtf8(paddedId.substring(0, 32));
  var iv = enc.IV.fromLength(16);
  var encrypter = enc.Encrypter(enc.AES(key, mode: enc.AESMode.cbc));
  
  String b64 = encrypter.encrypt(text, iv: iv).base64;
  print("Encrypted: $b64");
  
  try {
    String dec = encrypter.decrypt64(b64, iv: iv);
    print("Decrypted: $dec");
  } catch (e) {
    print("Error: $e");
  }
}
