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
      title: 'Lirika Music',
      theme: ThemeData.dark().copyWith(scaffoldBackgroundColor: const Color(0xFF0A0A0C)),
      home: const LirikaHome(),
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
    artwork: (j['artwork'] ?? {})['480x480'] ?? (j['artwork'] ?? {})['150x150'] ?? '',
  );
}

class LirikaHome extends StatefulWidget {
  const LirikaHome({super.key});
  @override
  State<LirikaHome> createState() => _LirikaHomeState();
}

class _LirikaHomeState extends State<LirikaHome> {
  final _player = AudioPlayer();
  final _searchCtrl = TextEditingController();
  final _host = 'https://audius.co';
  int _tab = 0;
  List<Track> _tracks = [];
  final List<Track> _liked = [], _history = [];
  Track? _current;
  bool _loading = false, _playing = false;

  @override
  void initState() {
    super.initState();
    _search('');
    _player.playerStateStream.listen((s) {
      if (mounted) setState(() => _playing = s.playing);
    });
  }

  Future<void> _search(String q) async {
    setState(() => _loading = true);
    final url = q.trim().isEmpty
        ? '$_host/v1/tracks/trending?limit=30&app_name=LirikaMusic'
        : '$_host/v1/tracks/search?query=${Uri.encodeComponent(q)}&limit=30&app_name=LirikaMusic';
    try {
      final res = await http.get(Uri.parse(url));
      if (res.statusCode == 200) {
        final list = jsonDecode(res.body)['data'] as List;
        setState(() => _tracks = list.map((e) => Track.fromJson(e)).toList());
      }
    } catch (_) {}
    if (mounted) setState(() => _loading = false);
  }

  Future<void> _play(Track t) async {
    setState(() {
      _current = t;
      _history.removeWhere((e) => e.id == t.id);
      _history.insert(0, t);
    });
    try {
      await _player.setUrl('$_host/v1/tracks/${t.id}/stream?app_name=LirikaMusic');
      _player.play();
    } catch (_) {}
  }

  void _toggleLike(Track t) {
    setState(() {
      if (_liked.any((e) => e.id == t.id)) {
        _liked.removeWhere((e) => e.id == t.id);
      } else {
        _liked.insert(0, t);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: _tab == 0 ? _buildWaveTab() : _tab == 1 ? _buildSearchTab() : _tab == 2 ? _buildListTab('Мне нравится', _liked) : _buildListTab('История', _history),
            ),
            if (_current != null) _buildMiniPlayer(),
            _buildBottomNav(),
          ],
        ),
      ),
    );
  }
  Widget _buildWaveTab() {
    return SingleChildScrollView(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Column(
        children: [
          Row(
            children: [
              const CircleAvatar(radius: 20, backgroundColor: Color(0xFF232329), child: Icon(Icons.person, color: Colors.white)),
              const SizedBox(width: 10),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                decoration: BoxDecoration(gradient: const LinearGradient(colors: [Color(0xFFFFD54F), Color(0xFFFFA000)]), borderRadius: BorderRadius.circular(14)),
                child: const Text('PLUS', style: TextStyle(color: Colors.black, fontWeight: FontWeight.w900, fontSize: 12)),
              ),
              const Spacer(),
              const Text('Lirika Music', style: TextStyle(color: Color(0xFFFFD54F), fontSize: 20, fontWeight: FontWeight.bold)),
              const Spacer(),
              IconButton(icon: const Icon(Icons.search, size: 28, color: Colors.white), onPressed: () => setState(() => _tab = 1)),
            ],
          ),
          const SizedBox(height: 24),
          Container(
            height: 300,
            width: double.infinity,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: RadialGradient(colors: [const Color(0xFFFF6D00), const Color(0xFFD500F9).withOpacity(0.55), Colors.transparent], stops: const [0.25, 0.65, 1.0]),
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                GestureDetector(
                  onTap: () { if (_tracks.isNotEmpty) _play(_tracks.first); },
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(_playing ? Icons.pause : Icons.play_arrow, size: 36, color: Colors.white),
                      const SizedBox(width: 8),
                      const Text('Моя волна', style: TextStyle(fontSize: 32, fontWeight: FontWeight.bold, color: Colors.white)),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                GestureDetector(
                  onTap: () => setState(() => _tab = 1),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 8),
                    decoration: BoxDecoration(color: Colors.white.withOpacity(0.22), borderRadius: BorderRadius.circular(20)),
                    child: const Text('≡ Настроить', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w600)),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                flex: 3,
                child: GestureDetector(
                  onTap: () => setState(() => _tab = 1),
                  child: Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(color: const Color(0xFF17171C), borderRadius: BorderRadius.circular(18)),
                    child: const Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text('Для вас', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                      SizedBox(height: 4),
                      Text('Популярное сейчас', style: TextStyle(color: Colors.grey, fontSize: 12)),
                    ]),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                flex: 2,
                child: GestureDetector(
                  onTap: () { _search(''); setState(() => _tab = 1); },
                  child: Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(color: const Color(0xFF17171C), borderRadius: BorderRadius.circular(18)),
                    child: const Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text('Тренды', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                      SizedBox(height: 4),
                      Text('Чарт 2026', style: TextStyle(color: Colors.grey, fontSize: 12)),
                    ]),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: GestureDetector(
                  onTap: () => setState(() => _tab = 2),
                  child: Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(color: const Color(0xFF17171C), borderRadius: BorderRadius.circular(18)),
                    child: Row(children: [
                      Container(width: 46, height: 46, decoration: BoxDecoration(color: const Color(0xFF00C853), borderRadius: BorderRadius.circular(12)), child: const Icon(Icons.favorite, color: Colors.white)),
                      const SizedBox(width: 10),
                      Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        const Text('Мне\nнравится', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                        Text('${_liked.length} треков', style: const TextStyle(color: Colors.grey, fontSize: 11)),
                      ]),
                    ]),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: GestureDetector(
                  onTap: () => setState(() => _tab = 3),
                  child: Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(color: const Color(0xFF17171C), borderRadius: BorderRadius.circular(18)),
                    child: Row(children: [
                      Container(width: 46, height: 46, decoration: BoxDecoration(color: const Color(0xFF26262E), borderRadius: BorderRadius.circular(12)), child: const Icon(Icons.history, color: Colors.white)),
                      const SizedBox(width: 10),
                      const Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text('История', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                        Text('Недавно играло', style: TextStyle(color: Colors.grey, fontSize: 10)),
                      ]),
                    ]),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
  Widget _buildSearchTab() {
    return Column(children: [
      Padding(
        padding: const EdgeInsets.all(12),
        child: TextField(
          controller: _searchCtrl,
          onSubmitted: _search,
          decoration: InputDecoration(
            hintText: 'Поиск музыки...',
            filled: true,
            fillColor: const Color(0xFF1C1C22),
            prefixIcon: const Icon(Icons.search),
            suffixIcon: IconButton(icon: const Icon(Icons.close), onPressed: () { _searchCtrl.clear(); _search(''); }),
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none),
          ),
        ),
      ),
      Expanded(child: _loading ? const Center(child: CircularProgressIndicator(color: Color(0xFFFFD54F))) : _trackListView(_tracks)),
    ]);
  }

  Widget _buildListTab(String title, List<Track> items) {
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Padding(padding: const EdgeInsets.all(16), child: Text(title, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold))),
      Expanded(child: items.isEmpty ? const Center(child: Text('Список пока пуст')) : _trackListView(items)),
    ]);
  }

  Widget _trackListView(List<Track> list) {
    return ListView.builder(
      itemCount: list.length,
      itemBuilder: (_, i) {
        final t = list[i];
        final isLiked = _liked.any((e) => e.id == t.id);
        return ListTile(
          leading: ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: t.artwork.isNotEmpty ? Image.network(t.artwork, width: 48, height: 48, fit: BoxFit.cover, errorBuilder: (_, __, ___) => _artBox()) : _artBox(),
          ),
          title: Text(t.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: _current?.id == t.id ? const Color(0xFFFFD54F) : Colors.white)),
          subtitle: Text(t.artist, maxLines: 1, overflow: TextOverflow.ellipsis),
          trailing: IconButton(icon: Icon(isLiked ? Icons.favorite : Icons.favorite_border, color: isLiked ? const Color(0xFF00C853) : Colors.grey), onPressed: () => _toggleLike(t)),
          onTap: () => _play(t),
        );
      },
    );
  }

  Widget _artBox() => Container(width: 48, height: 48, color: const Color(0xFF22222A), child: const Icon(Icons.music_note));

  Widget _buildMiniPlayer() {
    final isLiked = _liked.any((e) => e.id == _current!.id);
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(color: const Color(0xFF1A1A20), borderRadius: BorderRadius.circular(18)),
      child: Row(children: [
        ClipRRect(borderRadius: BorderRadius.circular(10), child: _current!.artwork.isNotEmpty ? Image.network(_current!.artwork, width: 44, height: 44, fit: BoxFit.cover, errorBuilder: (_, __, ___) => _artBox()) : _artBox()),
        const SizedBox(width: 10),
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(_current!.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.bold)),
          Text(_current!.artist, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12, color: Colors.grey)),
        ])),
        IconButton(icon: Icon(isLiked ? Icons.favorite : Icons.favorite_border, color: isLiked ? const Color(0xFF00C853) : Colors.white70), onPressed: () => _toggleLike(_current!)),
        GestureDetector(
          onTap: () => _playing ? _player.pause() : _player.play(),
          child: Container(width: 44, height: 44, decoration: const BoxDecoration(color: Colors.white, shape: BoxShape.circle), child: Icon(_playing ? Icons.pause : Icons.play_arrow, color: Colors.black, size: 28)),
        ),
      ]),
    );
  }

  Widget _buildBottomNav() {
    return Column(mainAxisSize: MainAxisSize.min, children: [
      Row(mainAxisAlignment: MainAxisAlignment.spaceAround, children: [
        IconButton(icon: Icon(Icons.music_note, color: _tab == 0 ? Colors.white : Colors.grey), onPressed: () => setState(() => _tab = 0)),
        IconButton(icon: Icon(Icons.search, color: _tab == 1 ? Colors.white : Colors.grey), onPressed: () => setState(() => _tab = 1)),
        IconButton(icon: Icon(Icons.favorite_border, color: _tab == 2 ? Colors.white : Colors.grey), onPressed: () => setState(() => _tab = 2)),
        IconButton(icon: Icon(Icons.menu_book, color: _tab == 3 ? Colors.white : Colors.grey), onPressed: () => setState(() => _tab = 3)),
      ]),
      const Padding(padding: EdgeInsets.only(bottom: 4), child: Text('By лирика#2026', style: TextStyle(color: Colors.grey, fontSize: 11))),
    ]);
  }
}
