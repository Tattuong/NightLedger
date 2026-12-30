import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'coin_hud.dart';
import 'shop.dart';
import 'ui.dart';
import 'wallet.dart';
import 'play.dart';

const moods = ['Peaceful', 'Strange', 'Joyful', 'Intense', 'Uneasy'];
const signs = [
  'Ocean',
  'Flight',
  'Home',
  'Animal',
  'City',
  'Forest',
  'Light',
  'People',
  'Travel',
  'School',
];
const starlight = Color(0xffebe5ff);
Future<void> initialize(Wallet w) async {}
Future<bool> record(
  Wallet w,
  String id,
  String title,
  String story,
  String mood,
  List<String> tags,
  String day,
  bool editing,
) => w.change((s, list) {
  final text = story.trim();
  if (text.isEmpty) return false;
  final index = list.indexWhere((e) => e['id'] == id);
  if (editing && index < 0) return false;
  final item = {
    'id': id,
    'name': title.trim().isEmpty ? text.split('\n').first : title.trim(),
    'story': text,
    'mood': mood,
    'tags': tags,
    'date': day,
    'starred': index >= 0 && list[index]['starred'] == true,
  };
  if (index < 0) {
    if (!list.any((e) => e['story'] == text)) w.reward(s);
    list.insert(0, item);
  } else {
    list[index] = item;
  }
  list.sort(
    (a, b) => ('${b['date']}${b['id']}').compareTo('${a['date']}${a['id']}'),
  );
  return true;
});
List<Map> matches(Wallet w, String query, String? tag) => w.groups
    .where(
      (m) =>
          (tag == null || m['tags'].contains(tag)) &&
          [
            m['name'],
            m['story'],
            m['mood'],
            ...m['tags'],
          ].join(' ').toLowerCase().contains(query.toLowerCase()),
    )
    .toList();

class Home extends StatefulWidget {
  final Wallet w;
  final Play p;
  const Home(this.w, this.p, {super.key});
  @override
  State<Home> createState() => _HomeState();
}

class _HomeState extends State<Home> {
  Wallet get w => widget.w;
  String query = '';
  String? tag;
  bool starsOnly = false;
  Future<void> write([Map? old]) async {
    String name = old?['name'] ?? '',
        story = old?['story'] ?? '',
        mood = old?['mood'] ?? moods.first,
        day = old?['date'] ?? w.today;
    final tags = List<String>.from(old?['tags'] ?? []);
    final done = await form<bool>(
      context,
      old == null ? 'Capture a dream' : 'Edit dream',
      (c, set) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(child: Text(shortDate(c, day), style: txt(16))),
              IconButton(
                tooltip: 'Dream date',
                icon: const Icon(Icons.calendar_month),
                onPressed: () async {
                  final d = await showDatePicker(
                    context: c,
                    initialDate: DateTime.parse(day),
                    firstDate: DateTime(1900),
                    lastDate: DateTime.now(),
                  );
                  if (c.mounted && d != null) set(() => day = dayKey(d));
                },
              ),
            ],
          ),
          input('Title (optional)', name, (s) => name = s, limit: 70),
          TextFormField(
            initialValue: story,
            minLines: 4,
            maxLines: 9,
            maxLength: 6000,
            onChanged: (v) => set(() => story = v),
            decoration: const InputDecoration(
              labelText: 'What do you remember?',
              alignLabelWithHint: true,
              border: OutlineInputBorder(),
            ),
          ),
          gap,
          Text('How did it feel?', style: txt(15)),
          chips(moods, mood, (m) => set(() => mood = m)),
          gap,
          Text('Recurring symbols', style: txt(15)),
          Wrap(
            spacing: 5,
            children: [
              for (final s in signs)
                FilterChip(
                  label: Text(s),
                  selected: tags.contains(s),
                  onSelected: (_) => set(() {
                    if (!tags.remove(s)) tags.add(s);
                  }),
                ),
            ],
          ),
          gap,
          FilledButton(
            onPressed: story.trim().isEmpty
                ? null
                : () => Navigator.pop(c, true),
            child: const Text('Save dream'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(c),
            child: const Text('Cancel'),
          ),
        ],
      ),
    );
    if (done != true) return;
    await record(
      w,
      old?['id'] ?? uid(),
      name,
      story,
      mood,
      tags,
      day,
      old != null,
    );
    if (mounted) {
      setState(() {
        query = '';
        tag = null;
        starsOnly = false;
        search.clear();
      });
    }
  }

  final search = TextEditingController();
  @override
  void dispose() {
    search.dispose();
    super.dispose();
  }

  Future<void> read(Map m) async {
    final action = await form<String>(
      context,
      m['name'],
      (c, set) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            "${shortDate(c, m['date'])} • ${m['mood']}",
            style: txt(14, w.tone),
          ),
          gap,
          SelectableText(
            m['story'],
            style: TextStyle(
              fontFamily: 'serif',
              fontSize: w.active(Item.toolB) ? 24 : 18,
              height: 1.55,
            ),
          ),
          gap,
          Wrap(
            spacing: 8,
            children: [
              for (final s in m['tags'])
                ActionChip(
                  label: Text(s),
                  onPressed: () {
                    setState(() => tag = s);
                    Navigator.pop(c);
                  },
                ),
            ],
          ),
          Wrap(
            children: [
              for (final a in [
                'Edit',
                'Delete',
                if (w.active(Item.toolC)) 'Copy',
              ])
                TextButton(
                  onPressed: () => Navigator.pop(c, a),
                  child: Text(a),
                ),
            ],
          ),
        ],
      ),
    );
    if (!mounted) return;
    if (action == 'Edit') await write(m);
    if (action == 'Copy') {
      await Clipboard.setData(
        ClipboardData(text: "${m['name']}\n${m['story']}"),
      );
    }
    if (action == 'Delete' && await confirm(context, 'Delete this dream?')) {
      await w.remove(m['id']);
    }
  }

  Future<void> patterns() async {
    final totals = {for (final t in signs) t: matches(w, '', t).length};
    final counts = totals.entries.where((p) => p.value > 0).toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    await form<void>(
      context,
      'Patterns',
      (c, set) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '${w.groups.length} dreams • ${w.groups.map((e) => e["date"]).toSet().length} nights',
          ),
          gap,
          for (final s in moods) ...[
            Text(s),
            progress(
              w.groups.where((e) => e['mood'] == s).length /
                  math.max(1, w.groups.length),
              w.tone,
            ),
            gap,
          ],
          Text('Symbols', style: txt(18)),
          if (counts.isEmpty)
            const Text('Tag a dream to connect its star with others.'),
          for (final pair in counts)
            ListTile(
              title: Text(pair.key),
              trailing: Text('${pair.value}'),
              onTap: () {
                setState(() {
                  tag = pair.key;
                  query = '';
                  search.clear();
                  starsOnly = false;
                });
                Navigator.pop(c);
              },
            ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final list = matches(
      w,
      query,
      tag,
    ).where((m) => !starsOnly || m['starred'] == true).toList();
    final dots = list.take(9).toList(), color = w.mark(const Color(0xffffd08d));
    return Scaffold(
      backgroundColor: w.surface(const Color(0xff141231)),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => write(),
        backgroundColor: color,
        foregroundColor: ink,
        icon: const Icon(Icons.edit_outlined),
        label: const Text('New dream'),
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 680),
            child: ListView.builder(
              padding: const EdgeInsets.only(bottom: 96),
              itemCount: list.length + 1,
              itemBuilder: (c, index) {
                if (index == 0) {
                  return Column(
                    children: [
                      Padding(
                        padding: const EdgeInsets.fromLTRB(14, 4, 14, 0),
                        child: Row(
                          children: [
                            const Expanded(
                              child: Text(
                                'NightLedger',
                                style: TextStyle(
                                  fontFamily: 'serif',
                                  fontSize: 24,
                                  color: starlight,
                                ),
                              ),
                            ),
                            IconButton(
                              tooltip: 'Patterns',
                              onPressed: patterns,
                              icon: const Icon(
                                Icons.auto_graph,
                                color: starlight,
                              ),
                            ),
                            CoinButton(w, () => openShop(c, w, widget.p)),
                          ],
                        ),
                      ),
                      SizedBox(
                        height: 264,
                        child: LayoutBuilder(
                          builder: (_, box) => Stack(
                            children: [
                              Positioned.fill(
                                child: CustomPaint(
                                  painter: Sky(dots, color, w.tone),
                                ),
                              ),
                              for (final (i, m) in dots.indexed)
                                Positioned(
                                  left: points[i].dx * box.maxWidth - 26,
                                  top: points[i].dy * 264 - 24,
                                  child: Column(
                                    children: [
                                      IconButton(
                                        tooltip: m['name'],
                                        onPressed: () => read(m),
                                        icon: Icon(
                                          Icons.auto_awesome,
                                          color: color,
                                        ),
                                      ),
                                      if (w.active(Item.toolA))
                                        SizedBox(
                                          width: 55,
                                          child: Text(
                                            m['name'],
                                            overflow: TextOverflow.ellipsis,
                                            style: txt(11, starlight),
                                          ),
                                        ),
                                    ],
                                  ),
                                ),
                              if (dots.isEmpty)
                                Align(
                                  alignment: const Alignment(0, .68),
                                  child: Padding(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 30,
                                    ),
                                    child: Text(
                                      w.groups.isEmpty
                                          ? 'Each dream becomes a star.\nShared symbols connect them.'
                                          : 'No matching dreams.',
                                      textAlign: TextAlign.center,
                                      style: txt(16, starlight, 650),
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 18),
                        child: Row(
                          children: [
                            Expanded(
                              child: TextField(
                                controller: search,
                                onChanged: (v) => setState(() => query = v),
                                style: txt(16, starlight),
                                decoration: const InputDecoration(
                                  hintText: 'Search your dreams',
                                  hintStyle: TextStyle(color: Colors.white70),
                                  prefixIcon: Icon(
                                    Icons.search,
                                    color: Colors.white70,
                                  ),
                                ),
                              ),
                            ),
                            IconButton(
                              tooltip: 'Favorites',
                              onPressed: () =>
                                  setState(() => starsOnly = !starsOnly),
                              icon: Icon(
                                starsOnly ? Icons.star : Icons.star_outline,
                                color: color,
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (tag != null)
                        InputChip(
                          label: Text(tag!),
                          onDeleted: () => setState(() => tag = null),
                        ),
                      Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 22,
                          vertical: 14,
                        ),
                        child: Row(
                          children: [
                            Text(
                              'DREAM ARCHIVE',
                              style: txt(12, color).copyWith(letterSpacing: 2),
                            ),
                            const Spacer(),
                            Text('${list.length}', style: txt(18, color)),
                          ],
                        ),
                      ),
                      if (w.groups.isEmpty)
                        Text(
                          'Write a few words while they are fresh.',
                          style: txt(14, starlight, 600),
                        ),
                    ],
                  );
                }
                final m = list[index - 1];
                return ListTile(
                  contentPadding: const EdgeInsets.symmetric(horizontal: 22),
                  onTap: () => read(m),
                  title: Text(
                    m['name'],
                    style: txt(19, starlight),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  subtitle: Text(
                    "${shortDate(c, m['date'])} · ${m['mood']}\n${m['tags'].join('  •  ')}",
                    style: txt(13, Colors.white70, 600),
                  ),
                  trailing: IconButton(
                    tooltip: 'Pin dream',
                    icon: Icon(
                      m['starred'] == true ? Icons.star : Icons.star_outline,
                      color: color,
                    ),
                    onPressed: () => w.change((s, l) {
                      final e = l.firstWhere((x) => x['id'] == m['id']);
                      e['starred'] = e['starred'] != true;
                    }),
                  ),
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}

const points = [
  Offset(.22, .35),
  Offset(.42, .65),
  Offset(.79, .59),
  Offset(.49, .17),
  Offset(.13, .78),
  Offset(.87, .24),
  Offset(.61, .84),
  Offset(.64, .4),
  Offset(.34, .12),
];

class Sky extends CustomPainter {
  final List<Map> dots;
  final Color color, tone;
  Sky(this.dots, this.color, this.tone);
  @override
  void paint(Canvas c, Size size) {
    final rand = math.Random(53);
    final p = Paint();
    final center = Offset(
      size.width * .5,
      size.height * (dots.isEmpty ? 0.34 : 0.44),
    );
    final r = dots.isEmpty ? 47.0 : 28.0;
    c.drawCircle(
      center,
      134,
      p
        ..shader = RadialGradient(
          colors: [tone, Colors.transparent],
        ).createShader(Rect.fromCircle(center: center, radius: 134)),
    );
    p.shader = null;
    for (int i = 0; i < 164; i++) {
      final point = Offset(
        rand.nextDouble() * size.width,
        rand.nextDouble() * size.height,
      );
      c.drawCircle(
        point,
        rand.nextDouble() * 1.5,
        p..color = Colors.white.withValues(alpha: rand.nextDouble() * .78),
      );
    }
    final moon = Path.combine(
      PathOperation.difference,
      Path()..addOval(Rect.fromCircle(center: center, radius: r)),
      Path()..addOval(
        Rect.fromCircle(
          center: center + Offset(r * .46, -r * .24),
          radius: r * .91,
        ),
      ),
    );
    c.drawPath(moon, p..color = color);
    Offset pos(int i) =>
        Offset(points[i].dx * size.width, points[i].dy * size.height);
    for (int i = 0; i < dots.length; i++) {
      for (int j = 0; j < i; j++) {
        if ((dots[i]['tags'] as List).any((t) => dots[j]['tags'].contains(t))) {
          c.drawLine(
            pos(i),
            pos(j),
            p
              ..color = color.withValues(alpha: .55)
              ..strokeWidth = 1.5,
          );
        }
      }
    }
  }

  @override
  bool shouldRepaint(Sky old) =>
      old.dots != dots || old.color != color || old.tone != tone;
}
