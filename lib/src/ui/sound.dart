import 'dart:io';

import 'package:material_ui/material_ui.dart';

import '../i18n.dart';
import '../sounds.dart';
import '../store.dart';

/// Lets the user hear and choose the alarm sound. Pops the new style.
class SoundPage extends StatefulWidget {
  const SoundPage({super.key, required this.style});
  final AlarmStyle style;

  @override
  State<SoundPage> createState() => _SoundPageState();
}

class _SoundPageState extends State<SoundPage> {
  final _preview = SoundPreview();
  late AlarmStyle _style = widget.style;
  List<PhoneSound>? _phone;

  /// What is playing: a sound id or a phone sound uri.
  String? _playing;
  bool _busy = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    if (Platform.isAndroid) {
      phoneSounds()
          .then((list) {
            if (mounted) setState(() => _phone = list);
          })
          .catchError((Object e) {
            if (mounted) setState(() => _phone = const []);
          });
    } else {
      _phone = const [];
    }
  }

  @override
  void dispose() {
    _preview.dispose();
    super.dispose();
  }

  Future<void> _stop() async {
    await _preview.stop();
    if (mounted) setState(() => _playing = null);
  }

  Future<void> _toggle(String key, Future<void> Function() play) async {
    if (_playing == key) return _stop();
    setState(() {
      _playing = key;
      _error = null;
    });
    try {
      await play();
    } catch (e) {
      if (mounted) setState(() => _error = '$e');
    }
  }

  Future<void> _choose(String sound, {String name = ''}) async {
    await _stop();
    setState(() => _style = _style.copyWith(sound: sound, soundName: name));
  }

  Future<void> _choosePhone(PhoneSound sound) async {
    await _run(() async {
      final id = await keepPhoneSound(sound);
      await _choose(id, name: sound.title);
    });
  }

  Future<void> _chooseFile() async {
    await _run(() async {
      final picked = await pickOwnSound();
      if (picked != null) await _choose(picked.$1, name: picked.$2);
    });
  }

  Future<void> _run(Future<void> Function() action) async {
    await _stop();
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await action();
    } catch (e) {
      if (mounted) setState(() => _error = '$e');
    }
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    final current = _style.sound;
    final ownFile = current.startsWith('file:sounds/own_sound');
    final phoneFile = current == 'file:sounds/phone_sound';
    return PopScope<AlarmStyle>(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) Navigator.of(context).pop(_style);
      },
      child: Scaffold(
        appBar: AppBar(title: Text(tr('Sound', 'Klingelton'))),
        body: ListView(
          padding: const EdgeInsets.only(bottom: 32),
          children: [
            if (_busy) const LinearProgressIndicator(),
            if (_error != null)
              Padding(
                padding: const EdgeInsets.all(16),
                child: Text(
                  _error!,
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
              ),
            _header(tr('Selected', 'Ausgewählt')),
            ListTile(
              leading: const Icon(Icons.check_circle),
              title: Text(soundLabel(_style)),
              trailing: _playButton(
                'current',
                () => _preview.play(current, volume: _style.volume),
              ),
            ),
            _header(tr('Built in', 'Eingebaut')),
            _option(
              AlarmStyle.defaultSound,
              tr('Phone default alarm', 'Standardwecker des Handys'),
              Icons.phone_android,
            ),
            for (final id in bundledSounds)
              _option('asset:$id', bundledName(id), Icons.music_note),
            _header(tr('Your own', 'Eigene')),
            ListTile(
              leading: Icon(
                ownFile ? Icons.radio_button_checked : Icons.audio_file,
              ),
              title: Text(tr('Choose an audio file…', 'Audiodatei wählen…')),
              subtitle: Text(
                ownFile
                    ? _style.soundName
                    : tr('MP3, M4A, OGG, WAV …', 'MP3, M4A, OGG, WAV …'),
              ),
              onTap: _busy ? null : _chooseFile,
            ),
            if (Platform.isAndroid) ...[
              _header(tr('Sounds on this phone', 'Töne auf diesem Handy')),
              if (_phone == null)
                const Padding(
                  padding: EdgeInsets.all(16),
                  child: Center(child: CircularProgressIndicator()),
                )
              else if (_phone!.isEmpty)
                ListTile(title: Text(tr('None found', 'Keine gefunden')))
              else
                for (final s in _phone!)
                  ListTile(
                    leading: Icon(
                      phoneFile && _style.soundName == s.title
                          ? Icons.radio_button_checked
                          : s.kind == 'alarm'
                          ? Icons.alarm
                          : Icons.ring_volume,
                    ),
                    title: Text(s.title),
                    trailing: _playButton(
                      s.uri,
                      () => _preview.playPhoneSound(s),
                    ),
                    onTap: _busy ? null : () => _choosePhone(s),
                  ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _option(String sound, String title, IconData icon) {
    final selected = _style.sound == sound;
    return ListTile(
      leading: Icon(selected ? Icons.radio_button_checked : icon),
      title: Text(title),
      selected: selected,
      trailing: _playButton(
        sound,
        () => _preview.play(sound, volume: _style.volume),
      ),
      onTap: () => _choose(sound),
    );
  }

  Widget _playButton(String key, Future<void> Function() play) => IconButton(
    tooltip: _playing == key ? tr('Stop', 'Stopp') : tr('Listen', 'Anhören'),
    icon: Icon(_playing == key ? Icons.stop_circle : Icons.play_circle),
    onPressed: () => _toggle(key, play),
  );

  Widget _header(String text) => Padding(
    padding: const EdgeInsets.fromLTRB(16, 20, 16, 4),
    child: Text(
      text,
      style: Theme.of(context).textTheme.titleSmall
          ?.copyWith(color: Theme.of(context).colorScheme.primary),
    ),
  );
}
