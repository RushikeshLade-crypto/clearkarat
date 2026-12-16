// Adds the permissions ClearKarat needs to the generated Android/iOS projects.
// Run after `flutter create`:   dart run tool/setup_platforms.dart
import 'dart:io';

void main() {
  _android();
  _ios();
  stdout.writeln('Platform files ready.');
}

void _android() {
  final f = File('android/app/src/main/AndroidManifest.xml');
  if (!f.existsSync()) {
    stderr.writeln('Android manifest not found. Run: flutter create . --platforms=android,ios');
    return;
  }
  var s = f.readAsStringSync();
  if (!s.contains('android.permission.CAMERA')) {
    const perms = '    <uses-permission android:name="android.permission.INTERNET"/>\n'
        '    <uses-permission android:name="android.permission.CAMERA"/>\n'
        '    <uses-permission android:name="android.permission.RECORD_AUDIO"/>\n';
    s = s.replaceFirst('<application', '${perms.trimLeft()}    <application');
  }
  // Allow plain http to a laptop on the same Wi-Fi during the hackathon. Use https in production.
  if (!s.contains('usesCleartextTraffic')) {
    s = s.replaceFirst('<application', '<application android:usesCleartextTraffic="true"');
  }
  // speech_to_text needs to see the device's speech recognition service (Android 11+).
  if (!s.contains('android.speech.RecognitionService')) {
    const intent = '        <intent>\n            <action android:name="android.speech.RecognitionService" />\n        </intent>\n';
    if (s.contains('<queries>')) {
      s = s.replaceFirst('<queries>', '<queries>\n$intent');
    } else {
      s = s.replaceFirst('</manifest>', '    <queries>\n$intent    </queries>\n</manifest>');
    }
  }
  f.writeAsStringSync(s);
  stdout.writeln('Patched ${f.path}');
}

void _ios() {
  final f = File('ios/Runner/Info.plist');
  if (!f.existsSync()) return;
  var s = f.readAsStringSync();
  if (s.contains('NSCameraUsageDescription')) return;
  const extra = '''
	<key>NSCameraUsageDescription</key>
	<string>Scan the QR code on a gold challan.</string>
	<key>NSMicrophoneUsageDescription</key>
	<string>Record gold entries by voice.</string>
	<key>NSSpeechRecognitionUsageDescription</key>
	<string>Turn your voice into a draft gold entry.</string>
	<key>NSAppTransportSecurity</key>
	<dict>
		<key>NSAllowsArbitraryLoads</key>
		<true/>
	</dict>
''';
  final i = s.lastIndexOf('</dict>');
  s = s.substring(0, i) + extra + s.substring(i);
  f.writeAsStringSync(s);
  stdout.writeln('Patched ${f.path}');
}
