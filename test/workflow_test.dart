import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart' hide matches;
import 'package:app_nightledger/activity.dart';
import 'package:app_nightledger/wallet.dart';
import 'package:app_nightledger/config.dart';
import 'package:app_nightledger/main.dart';
import 'factory_test.dart' show Memory, FakePlay, tap;

void main() {
  test(
    'Edit a dream and filter its symbols without duplicate rewards',
    () async {
      final w = Wallet(Memory());
      await record(
        w,
        '1',
        'Cloud',
        'Flying over water',
        'Joyful',
        ['Ocean'],
        w.today,
        false,
      );
      await record(
        w,
        '1',
        'Sky',
        'Flying again',
        'Peaceful',
        ['Flight'],
        w.today,
        true,
      );
      expect(w.coins, 2);
      expect(matches(w, 'again', 'Flight'), hasLength(1));
      expect(matches(w, '', 'Ocean'), isEmpty);
      expect(
        await record(w, '2', '', '   ', 'Joyful', [], w.today, false),
        false,
      );
    },
  );
  testWidgets('First action offline, save state and return', (t) async {
    final box = Memory();
    final w = Wallet(box);
    await initialize(w);
    await t.pumpWidget(Root(w, FakePlay(w)));
    await t.pump();
    await tap(t, find.text('New dream'));
    await tap(t, find.text('Cancel'));
    expect(w.groups, isEmpty);
    await tap(t, find.text('New dream'));
    await t.enterText(find.byType(TextFormField).last, 'I flew over trees');
    await tap(t, find.text('Save dream'));
    expect(Wallet(box).groups.single['story'], 'I flew over trees');
    expect(w.coins, 2);
    await t.pumpWidget(const SizedBox.shrink());
  });
  testWidgets('Every shop option applies and can be toggled off and reused', (
    t,
  ) async {
    t.view.physicalSize = const Size(340, 715);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.resetPhysicalSize);
    addTearDown(t.view.resetDevicePixelRatio);
    final w = Wallet(Memory());
    await initialize(w);
    final p = FakePlay(w);
    await w.deliver(packs.keys.last, 'credit');
    await t.pumpWidget(Root(w, p));
    await t.pumpAndSettle();
    for (final item in Item.values) {
      await tap(t, find.byKey(const Key('coin-shop')));
      await tap(
        t,
        find.text(switch (item.category) {
          Category.skin => 'Stars',
          Category.theme => 'Colors',
          Category.wallpaper => 'Scenes',
          Category.tools => 'Tools',
        }).last,
      );
      final target = find.byKey(ValueKey(item.name));
      if (target.evaluate().isEmpty) {
        await t.scrollUntilVisible(
          target,
          100,
          scrollable: find.byType(Scrollable).last,
        );
      }
      await tap(t, target);
      expect(w.active(item), true);
      await t.pageBack();
      await t.pumpAndSettle();
      expect(find.byType(Home), findsOneWidget);
      final balance = w.coins;
      await w.apply(item);
      await t.pump();
      expect(w.active(item), false);
      await w.apply(item);
      await t.pump();
      expect(w.coins, balance);
    }
    await w.resetLook();
    await t.pump();
    expect(w.active(Item.rare), false);
    await t.pumpWidget(const SizedBox.shrink());
  });
}
