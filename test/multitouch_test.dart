import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tetris_battle/game/battle_controller.dart';
import 'package:tetris_battle/widgets/touch_controls.dart';

void main() {
  testWidgets('双指可同时触发两侧触控（互不抢占）', (tester) async {
    final battle = BattleController()..start();
    final p1ColBefore = battle.p1.activeCol;
    final p2ColBefore = battle.p2.activeCol;

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ListenableBuilder(
            listenable: battle,
            builder: (context, _) => Column(
              children: [
                Expanded(
                  child: Center(
                    child: TouchControls(
                      accent: const Color(0xFFF4A261),
                      onLeft: battle.p2Left,
                      onRight: battle.p2Right,
                      onSoft: battle.p2Soft,
                      onHard: () {},
                      onRotateCw: () {},
                      onRotateCcw: () {},
                      onHold: () {},
                    ),
                  ),
                ),
                Expanded(
                  child: Center(
                    child: TouchControls(
                      accent: const Color(0xFF2EC4B6),
                      onLeft: battle.p1Left,
                      onRight: battle.p1Right,
                      onSoft: battle.p1Soft,
                      onHard: () {},
                      onRotateCw: () {},
                      onRotateCcw: () {},
                      onHold: () {},
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );

    // Find "右" labels — one in each pad (P2 top, P1 bottom).
    final rights = find.text('右');
    expect(rights, findsNWidgets(2));

    final p2Right = tester.getCenter(rights.at(0));
    final p1Right = tester.getCenter(rights.at(1));

    // Start both pointers before either lifts — true multi-touch.
    final g2 = await tester.startGesture(p2Right);
    final g1 = await tester.startGesture(p1Right);
    await tester.pump();
    await g2.up();
    await g1.up();
    await tester.pump();

    expect(battle.p1.activeCol, greaterThan(p1ColBefore));
    expect(battle.p2.activeCol, greaterThan(p2ColBefore));

    battle.dispose();
  });
}
