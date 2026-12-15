import 'dart:async';
import 'dart:convert';
import 'dart:ui';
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
      theme: ThemeData.dark().copyWith(scaffoldBackgroundColor: const Color(0xFF08080A)),
      home: const LirikaHome(),
    );
  }
}

class Track {
  final String id, title, artist, artwork, streamUrl;
  Track({required this.id, required this.title, required this.artist, required this.artwork, required this.streamUrl});
}

class LirikaHome extends StatefulWidget {
  const LirikaHome({super.key});
  @override
  State<LirikaHome> createState() => _LirikaHomeState();
}

class _LirikaHomeState extends State<LirikaHome> with SingleTickerProviderStateMixin {
  final _player = AudioPlayer();
  final _searchCtrl = TextEditingController();
  late AnimationController _pulseCtrl;
  Timer? _debounce;

  int _tab = 0;
  String _waveMood = 'Популярное';
  List<Track> _tracks = [];
  final List<Track> _liked = [], _history = [];
  Track? _current;
  bool _loading = false, _playing = false;

  @override
  void initState() {
    super.initState();
    _pulseCtrl = AnimationController(vsync: this, duration: const Duration(seconds: 3))..repeat(reverse: true);
    _search('Miyagi');
    _player.playerStateStream.listen((s) {
      if (mounted) setState(() => _playing = s.playing);
      if (s.processingState == ProcessingState.completed) _nextTrack();
    });
  }

  Future<void> _search(String q) async {
    final query = q.trim().isEmpty ? 'Top Hits 2026' : q.trim();
    setState(() => _loading = true);
    List<Track> found = [];

    // 1. Поиск через Deezer API (мгновенно работает в РФ и по всему миру)
    try {
      final res = await http.get(Uri.https('api.' + 'deezer.com', '/search', {'q': query, 'limit': '30'})}&limit=30')).timeout(const Duration(seconds: 5));
      if (res.statusCode == 200) {
        final data = jsonDecode(res.body)['data'] as List? ?? [];
        for (var j in data) {
          final preview = j['preview']?.toString() ?? '';
          if (preview.isNotEmpty) {
            found.add(Track(
              id: j['id'].toString(),
              title: j['title'] ?? 'Без названия',
              artist: (j['artist'] ?? {})['name'] ?? 'Артист',
              artwork: (j['album'] ?? {})['cover_medium'] ?? '',
              streamUrl: preview,
            ));
          }
        }
      }
    } catch (_) {}

    // 2. Резервный источник iTunes API
    if (found.isEmpty) {
      try {
        final res = await http.get(Uri.https('itunes.' + 'apple.com', '/search', {'term': query, 'media': 'music', 'limit': '30'})}&media=music&limit=30')).timeout(const Duration(seconds: 5));
        if (res.statusCode == 200) {
          final data = jsonDecode(res.body)['results'] as List? ?? [];
          for (var j in data) {
            final preview = j['previewUrl']?.toString() ?? '';
            if (preview.isNotEmpty) {
              found.add(Track(
                id: j['trackId'].toString(),
                title: j['trackName'] ?? 'Без названия',
                artist: j['artistName'] ?? 'Артист',
                artwork: (j['artworkUrl100'] ?? '').toString().replaceAll('100x100', '400x400'),
                streamUrl: preview,
              ));
            }
          }
        }
      } catch (_) {}
    }

    if (mounted) {
      setState(() {
        _tracks = found;
        _loading = false;
      });
    }
  }

  void _onSearchChanged(String val) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 450), () => _search(val));
  }

  Future<void> _play(Track t) async {
    setState(() {
      _current = t;
      _history.removeWhere((e) => e.id == t.id);
      _history.insert(0, t);
    });
    try {
      await _player.setUrl(t.streamUrl);
      _player.play();
    } catch (_) {}
  }

  void _nextTrack() {
    if (_tracks.isEmpty) return;
    final idx = _current == null ? -1 : _tracks.indexWhere((e) => e.id == _current!.id);
    _play(_tracks[(idx + 1) % _tracks.length]);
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
  Widget _glassBox({required Widget child, double radius = 20, EdgeInsets? padding, Color? tint}) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
        child: Container(
          padding: padding ?? const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: (tint ?? Colors.white).withOpacity(0.07),
            borderRadius: BorderRadius.circular(radius),
            border: Border.all(color: Colors.white.withOpacity(0.14), width: 1),
          ),
          child: child,
        ),
      ),
    );
  }

  void _openMoodSheet() {
    final moods = ['Популярное', 'Фонк', 'Рэп', 'Рок', 'Электроника', 'Для сна'];
    showModalBottomSheet(
      context: context,
      backgroundColor: const Color(0xFF141418),
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (_) => Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('Настройка Моей волны', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
            const SizedBox(height: 16),
            Wrap(
              spacing: 10,
              runSpacing: 10,
              children: moods.map((m) => ChoiceChip(
                label: Text(m),
                selected: _waveMood == m,
                selectedColor: const Color(0xFFFF6D00),
                onSelected: (_) {
                  setState(() => _waveMood = m);
                  Navigator.pop(context);
                  _search(m);
                  if (_tracks.isNotEmpty) _play(_tracks.first);
                },
              )).toList(),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Stack(
        children: [
          Positioned(
            top: -80, left: -60,
            child: Container(width: 260, height: 260, decoration: BoxDecoration(shape: BoxShape.circle, color: const Color(0xFFFF6D00).withOpacity(0.18))),
          ),
          Positioned(
            bottom: 80, right: -80,
            child: Container(width: 280, height: 280, decoration: BoxDecoration(shape: BoxShape.circle, color: const Color(0xFFD500F9).withOpacity(0.15))),
          ),
          SafeArea(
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
        ],
      ),
    );
  }

  Widget _buildWaveTab() {
    return SingleChildScrollView(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Column(
        children: [
          Row(children: [
            Container(
              width: 40, height: 40,
              decoration: BoxDecoration(shape: BoxShape.circle, gradient: const LinearGradient(colors: [Color(0xFFFF6D00), Color(0xFFFFD54F)])),
              child: const Center(child: Text('L', style: TextStyle(color: Colors.black, fontWeight: FontWeight.w900, fontSize: 20))),
            ),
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
          ]),
          const SizedBox(height: 18),
          AnimatedBuilder(
            animation: _pulseCtrl,
            builder: (_, child) {
              final scale = 0.94 + (_pulseCtrl.value * 0.08);
              return Transform.scale(scale: _playing ? scale : 1.0, child: child);
            },
            child: Container(
              height: 290,
              width: double.infinity,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(colors: [const Color(0xFFFF6D00), const Color(0xFFD500F9).withOpacity(0.6), Colors.transparent], stops: const [0.22, 0.62, 1.0]),
              ),
              child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                GestureDetector(
                  onTap: () {
                    if (_current != null) {
                      _playing ? _player.pause() : _player.play();
                    } else if (_tracks.isNotEmpty) {
                      _play(_tracks.first);
                    }
                  },
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    Icon(_playing ? Icons.pause : Icons.play_arrow, size: 38, color: Colors.white),
                    const SizedBox(width: 6),
                    const Text('Моя волна', style: TextStyle(fontSize: 32, fontWeight: FontWeight.bold, color: Colors.white)),
                  ]),
                ),
                const SizedBox(height: 14),
                GestureDetector(
                  onTap: _openMoodSheet,
                  child: _glassBox(
                    radius: 22,
                    padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 8),
                    tint: Colors.white,
                    child: Text('≡ $_waveMood', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600)),
                  ),
                ),
              ]),
            ),
          ),
          const SizedBox(height: 14),
          Row(children: [
            Expanded(
              flex: 3,
              child: GestureDetector(
                onTap: () { _search('Новинки 2026'); setState(() => _tab = 1); },
                child: _glassBox(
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
                onTap: () { _search('Чарт 2026'); setState(() => _tab = 1); },
                child: _glassBox(
                  child: const Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('Тренды', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                    SizedBox(height: 4),
                    Text('Чарт 2026', style: TextStyle(color: Colors.grey, fontSize: 12)),
                  ]),
                ),
              ),
            ),
          ]),
          const SizedBox(height: 12),
          Row(children: [
            Expanded(
              child: GestureDetector(
                onTap: () => setState(() => _tab = 2),
                child: _glassBox(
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
                child: _glassBox(
                  child: Row(children: [
                    Container(width: 46, height: 46, decoration: BoxDecoration(color: Colors.white.withOpacity(0.12), borderRadius: BorderRadius.circular(12)), child: const Icon(Icons.history, color: Colors.white)),
                    const SizedBox(width: 10),
                    const Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text('История', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                      Text('Недавно играло', style: TextStyle(color: Colors.grey, fontSize: 10)),
                    ]),
                  ]),
                ),
              ),
            ),
          ]),
        ],
      ),
    );
  }
  Widget _buildSearchTab() {
    return Column(children: [
      Padding(
        padding: const EdgeInsets.all(12),
        child: _glassBox(
          radius: 16,
          padding: const EdgeInsets.symmetric(horizontal: 8),
          child: TextField(
            controller: _searchCtrl,
            onChanged: _onSearchChanged,
            onSubmitted: _search,
            decoration: InputDecoration(
              hintText: 'Введите трек или артиста...',
              prefixIcon: const Icon(Icons.search, color: Color(0xFFFFD54F)),
              suffixIcon: IconButton(icon: const Icon(Icons.close), onPressed: () { _searchCtrl.clear(); _search(''); }),
              border: InputBorder.none,
            ),
          ),
        ),
      ),
      Expanded(
        child: _loading
            ? const Center(child: CircularProgressIndicator(color: Color(0xFFFFD54F)))
            : _tracks.isEmpty
                ? const Center(child: Text('Ничего не найдено'))
                : _trackListView(_tracks),
      ),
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
            borderRadius: BorderRadius.circular(10),
            child: t.artwork.isNotEmpty ? Image.network(t.artwork, width: 48, height: 48, fit: BoxFit.cover, errorBuilder: (_, __, ___) => _artBox()) : _artBox(),
          ),
          title: Text(t.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: _current?.id == t.id ? const Color(0xFFFFD54F) : Colors.white, fontWeight: FontWeight.w600)),
          subtitle: Text(t.artist, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.grey)),
          trailing: IconButton(icon: Icon(isLiked ? Icons.favorite : Icons.favorite_border, color: isLiked ? const Color(0xFF00C853) : Colors.grey), onPressed: () => _toggleLike(t)),
          onTap: () => _play(t),
        );
      },
    );
  }

  Widget _artBox() => Container(width: 48, height: 48, color: const Color(0xFF22222A), child: const Icon(Icons.music_note));

  Widget _buildMiniPlayer() {
    final isLiked = _liked.any((e) => e.id == _current!.id);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      child: _glassBox(
        radius: 20,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        child: Row(children: [
          ClipRRect(borderRadius: BorderRadius.circular(10), child: _current!.artwork.isNotEmpty ? Image.network(_current!.artwork, width: 44, height: 44, fit: BoxFit.cover, errorBuilder: (_, __, ___) => _artBox()) : _artBox()),
          const SizedBox(width: 10),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(_current!.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.bold)),
            Text(_current!.artist, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12, color: Colors.grey)),
          ])),
          IconButton(icon: Icon(isLiked ? Icons.favorite : Icons.favorite_border, color: isLiked ? const Color(0xFF00C853) : Colors.white70), onPressed: () => _toggleLike(_current!)),
          IconButton(icon: const Icon(Icons.skip_next, color: Colors.white), onPressed: _nextTrack),
          GestureDetector(
            onTap: () => _playing ? _player.pause() : _player.play(),
            child: Container(width: 42, height: 42, decoration: const BoxDecoration(color: Colors.white, shape: BoxShape.circle), child: Icon(_playing ? Icons.pause : Icons.play_arrow, color: Colors.black, size: 26)),
          ),
        ]),
      ),
    );
  }

  Widget _buildBottomNav() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 0, 12, 6),
      child: _glassBox(
        radius: 22,
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Row(mainAxisAlignment: MainAxisAlignment.spaceAround, children: [
            IconButton(icon: Icon(Icons.music_note, color: _tab == 0 ? const Color(0xFFFFD54F) : Colors.grey), onPressed: () => setState(() => _tab = 0)),
            IconButton(icon: Icon(Icons.search, color: _tab == 1 ? const Color(0xFFFFD54F) : Colors.grey), onPressed: () => setState(() => _tab = 1)),
            IconButton(icon: Icon(Icons.favorite_border, color: _tab == 2 ? const Color(0xFFFFD54F) : Colors.grey), onPressed: () => setState(() => _tab = 2)),
            IconButton(icon: Icon(Icons.history, color: _tab == 3 ? const Color(0xFFFFD54F) : Colors.grey), onPressed: () => setState(() => _tab = 3)),
          ]),
          const Text('By лирика#2026', style: TextStyle(color: Colors.grey, fontSize: 10)),
        ]),
      ),
    );
  }
}
