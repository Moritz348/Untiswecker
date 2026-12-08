import 'dart:io';

import 'package:audioplayers/audioplayers.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';

import 'i18n.dart';
import 'store.dart';

/// Tones shipped with the app, in assets/sounds/.
const bundledSounds = ['classic', 'chime', 'rising', 'digital', 'morning'];

String bundledName(String id) => switch (id) {
  'classic' => tr('Classic beep', 'Klassisches Piepen'),
  'chime' => tr('Gentle chime', 'Sanfter Gong'),
  'rising' => tr('Rising siren', 'Steigende Sirene'),
  'digital' => tr('Digital watch', 'Digitaluhr'),
  'morning' => tr('Morning melody', 'Morgenmelodie'),
  _ => id,
};

String soundLabel(AlarmStyle style) {
  final sound = style.sound;
  if (sound == AlarmStyle.defaultSound) {
    return tr('Phone default alarm', 'Standardwecker des Handys');
  }
  if (sound.startsWith('asset:')) return bundledName(sound.substring(6));
  return style.soundName.isEmpty
      ? tr('Own sound', 'Eigener Ton')
      : style.soundName;
}

/// What the alarm plugin expects: null, an asset path or a Documents path.
String? alarmAudioPath(String sound) {
  if (sound.startsWith('asset:')) {
    return 'assets/sounds/${sound.substring(6)}.mp3';
  }
  if (sound.startsWith('file:')) return sound.substring(5);
  return null;
}

/// A sound saved on the phone, such as an alarm tone from the system.
class PhoneSound {
  const PhoneSound(this.title, this.uri, this.kind);
  final String title;
  final String uri;

  /// 'alarm' or 'ringtone'.
  final String kind;
}

const _channel = MethodChannel('untiswecker/sounds');

/// The alarm and ring tones installed on the phone (Android only).
Future<List<PhoneSound>> phoneSounds() async {
  if (!Platform.isAndroid) return const [];
  final list = await _channel.invokeListMethod<Map>('list') ?? const [];
  return [
    for (final m in list)
      PhoneSound(m['title'] as String, m['uri'] as String, m['kind'] as String),
  ];
}

/// Copies a sound into the app, because the alarm plugin only plays files.
/// Returns the 'file:' sound id.
Future<String> keepPhoneSound(PhoneSound sound) async {
  const relative = 'sounds/phone_sound';
  final target = await _documentsFile(relative);
  await _channel.invokeMethod<void>('copy', {
    'uri': sound.uri,
    'path': target.path,
  });
  return 'file:$relative';
}

/// Lets the user choose an audio file and copies it into the app.
/// Returns the 'file:' sound id and file name, or null if cancelled.
Future<(String, String)?> pickOwnSound() async {
  final picked = await FilePicker.pickFile(type: FileType.audio);
  if (picked == null) return null;
  final ext = picked.name.contains('.')
      ? picked.name.substring(picked.name.lastIndexOf('.'))
      : '';
  final relative = 'sounds/own_sound$ext';
  final target = await _documentsFile(relative);
  await target.writeAsBytes(await picked.readAsBytes(), flush: true);
  return ('file:$relative', picked.name);
}

Future<File> _documentsFile(String relative) async {
  final dir = await getApplicationDocumentsDirectory();
  final file = File('${dir.path}/$relative');
  await file.parent.create(recursive: true);
  return file;
}

/// Plays a sound briefly so the user can hear it before choosing.
class SoundPreview {
  final _player = AudioPlayer();
  bool _native = false;

  Future<void> play(String sound, {double volume = 1}) async {
    await stop();
    if (sound == AlarmStyle.defaultSound) {
      if (!Platform.isAndroid) return;
      _native = true;
      await _channel.invokeMethod<void>('play', {'uri': null});
    } else if (sound.startsWith('asset:')) {
      await _player.setVolume(volume);
      await _player.play(AssetSource('sounds/${sound.substring(6)}.mp3'));
    } else if (sound.startsWith('file:')) {
      final file = await _documentsFile(sound.substring(5));
      await _player.setVolume(volume);
      await _player.play(DeviceFileSource(file.path));
    }
  }

  Future<void> playPhoneSound(PhoneSound sound) async {
    await stop();
    _native = true;
    await _channel.invokeMethod<void>('play', {'uri': sound.uri});
  }

  Future<void> stop() async {
    await _player.stop();
    if (_native && Platform.isAndroid) {
      _native = false;
      await _channel.invokeMethod<void>('stop');
    }
  }

  Future<void> dispose() async {
    await stop();
    await _player.dispose();
  }
}
