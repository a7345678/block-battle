import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:tetris_battle/main.dart' as game;
import 'package:tetris_battle/widgets/board_view.dart';

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('Open a local match and the online lobby', (tester) async {
    game.main();
    await tester.pumpAndSettle();
    expect(find.text('方块对战'), findsOneWidget);

    await tester.tap(find.text('同屏对战'));
    await tester.pumpAndSettle();
    expect(find.byType(BoardView), findsNWidgets(2));
    await binding.takeScreenshot('01-local-battle');

    await tester.tap(find.byTooltip('返回'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('联机对战'));
    await tester.pumpAndSettle();
    expect(find.text('创建房间'), findsOneWidget);
    expect(find.text('加入房间'), findsOneWidget);
    await binding.takeScreenshot('02-online-lobby');
  });
}
