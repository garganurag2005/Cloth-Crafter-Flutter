import 'dart:typed_data';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloth_crafter/main.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('voice bytes form mono 16 kHz PCM WAV with a 20 second cap', () {
    final audio = voiceWav(Uint8List(700001)..[0] = 45);
    final h = ByteData.sublistView(audio);
    expect(audio.length, 640044);
    expect(String.fromCharCodes(audio.take(4)), 'RIFF');
    expect(h.getUint32(4, Endian.little), audio.length - 8);
    expect(h.getUint32(24, Endian.little), 16000);
    expect(h.getUint32(40, Endian.little), 640000);
    expect(audio[44], 45);
    expect(voiceWav(Uint8List(321)).length, 364);
  });
  test('ring expiry and connected call expiry', () {
    final now = DateTime.now();
    final call = <String, dynamic>{'started': Timestamp.fromDate(now)};
    expect(currentCall(null, now), false);
    expect(currentCall(call, now.add(const Duration(seconds: 44))), true);
    expect(currentCall(call, now.add(const Duration(seconds: 45))), false);
    call['answer'] = 'ok';
    expect(currentCall(call, now.add(const Duration(minutes: 4))), true);
    expect(currentCall(call, now.add(const Duration(hours: 1))), false);
  });
}
