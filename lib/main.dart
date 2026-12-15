import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:just_audio/just_audio.dart';

void main() => runApp(const LirikaMusicApp());

class LirikaMusicApp extends StatelessWidget {
  const LirikaMusicApp({super.key});
  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: ThemeData.dark(useMaterial3: true),
      home: const MusicHomeScreen(),
    );
  }
}

class Track {
  final String id, title, artist, artwork;
  Track({required this.id, required this.title, required this.artist, required this.artwork});
  factory Track.fromJson(Map<String, dynamic> j) => Track(
    id: j['id'].toString(),
    title: j['title'] ?? 'Без названия',
    artist: (j['user'] ?? {})['name'] ?? 'Неизвестный',
    artwork: (j['artwork'] ?? {})['480x480'] ?? '',
  );
}

class MusicHomeScreen extends StatefulWidget {
  const MusicHomeScreen({super.key});
  @override
  State<MusicHomeScreen> createState() => _MusicHomeScreenState();
}

class _MusicHomeScreenState extends State<MusicHomeScreen> {
  final _player = AudioPlayer();
  final _searchCtrl = TextEditingController();
  final _host = 'https://audius.co';
  List<Track> _tracks = [];
  Track? _current;
  bool _loading = false, _playing = false;

  @override
  void initState() {
    super.initState();
    _fetch('$_host/v1/tracks/trending?limit=30&app_name=LirikaMusic');
    _player.playerStateStream.listen((s) {
      if (mounted) setState(() => _playing = s.playing);
    });
  }

  Future<void> _fetch(String url) async {
    setState(() => _loading = true);
    try {
      final res = await http.get(Uri.parse(url));
      if (res.statusCode == 200) {
        final list = jsonDecode(res.body)['data'] as List;
        setState(() => _tracks = list.map((e) => Track.fromJson(e)).toList());
      }
    } catch (_) {}
    if (mounted) setState(() => _loading = false);
  }

  void _search(String q) {
    if (q.trim().isEmpty) {
      _fetch('$_host/v1/tracks/trending?limit=30&app_name=LirikaMusic');
    } else {
      _fetch('$_host/v1/tracks/search?query=${Uri.encodeComponent(q)}&limit=30&app_name=LirikaMusic');
    }
  }

  Future<void> _play(Track t) async {
    setState(() => _current = t);
    try {
      await _player.setUrl('$_host/v1/tracks/${t.id}/stream?app_name=LirikaMusic');
      _player.play();
    } catch (_) {}
  }

  @override
  void dispose() {
    _player.dispose();
    _searchCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: TextField(
          controller: _searchCtrl,
          onSubmitted: _search,
          decoration: InputDecoration(
            hintText: 'Поиск музыки...',
            prefixIcon: const Icon(Icons.search),
            suffixIcon: IconButton(
              icon: const Icon(Icons.clear),
              onPressed: () { _searchCtrl.clear(); _search(''); },
            ),
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
            filled: true,
          ),
        ),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : ListView.builder(
              itemCount: _tracks.length,
              itemBuilder: (_, i) {
                final t = _tracks[i];
                final active = _current?.id == t.id;
                return ListTile(
                  leading: t.artwork.isNotEmpty
                      ? Image.network(t.artwork, width: 48, height: 48, fit: BoxFit.cover, errorBuilder: (_, __, ___) => const Icon(Icons.music_note))
                      : const Icon(Icons.music_note, size: 40),
                  title: Text(t.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: active ? Colors.amber : null)),
                  subtitle: Text(t.artist, maxLines: 1, overflow: TextOverflow.ellipsis),
                  onTap: () => _play(t),
                );
              },
            ),
      bottomNavigationBar: _current == null ? null : SafeArea(
        child: ListTile(
          tileColor: Colors.black45,
          title: Text(_current!.title, maxLines: 1, overflow: TextOverflow.ellipsis),
          subtitle: Text(_current!.artist, maxLines: 1, overflow: TextOverflow.ellipsis),
          trailing: IconButton(
            iconSize: 40,
            icon: Icon(_playing ? Icons.pause_circle : Icons.play_circle, color: Colors.amber),
            onPressed: () => _playing ? _player.pause() : _player.play(),
          ),
        ),
      ),
    );
  }
}
