import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:metro_ui/app.dart';
import 'package:metro_ui/page.dart';
import 'package:metro_ui/page_scaffold.dart';

void main() {
  late final back = find.bySemanticsLabel('Back');
  testWidgets('root show is independent of callbacks and never pops the root', (
    t,
  ) async {
    await t.pumpWidget(
      const MetroApp(
        home: MetroPageScaffold(
          backButtonVisibility: MetroBackButtonVisibility.show,
          body: Text('root'),
        ),
      ),
    );
    await t.pumpAndSettle();
    expect(back, findsOneWidget);
    await t.tap(back);
    await t.pumpAndSettle();
    expect(find.text('root'), findsOneWidget);
  });
  testWidgets('root callback works with automatic, shown and hidden Back', (
    t,
  ) async {
    final mode = ValueNotifier(MetroBackButtonVisibility.auto);
    addTearDown(mode.dispose);
    int calls = 0;
    await t.pumpWidget(
      MetroApp(
        home: ValueListenableBuilder<MetroBackButtonVisibility>(
          valueListenable: mode,
          builder: (context, value, child) => MetroPageScaffold(
            backButtonVisibility: value,
            onWillPop: () async {
              calls++;
              return false;
            },
            body: const Text('root'),
          ),
        ),
      ),
    );
    await t.pumpAndSettle();
    expect(back, findsNothing);
    mode.value = MetroBackButtonVisibility.show;
    await t.pumpAndSettle();
    await t.tap(back);
    await t.pumpAndSettle();
    expect(calls, 1);
    mode.value = MetroBackButtonVisibility.hide;
    await t.pumpAndSettle();
    expect(back, findsNothing);
    await t.binding.handlePopRoute();
    await t.pumpAndSettle();
    expect(calls, 2);
  });
  testWidgets('child defaults to visible, hide preserves system Back', (
    t,
  ) async {
    await t.pumpWidget(
      const MetroApp(home: MetroPageScaffold(body: Text('root'))),
    );
    await t.pumpAndSettle();
    expect(back, findsNothing);
    final nav = Navigator.of(t.element(find.text('root')));
    for (final hidden in [false, true]) {
      nav.push(
        MetroPageRoute<void>(
          builder: (_) => hidden
              ? const MetroPageScaffold(
                  backButtonVisibility: MetroBackButtonVisibility.hide,
                  body: Text('child'),
                )
              : const MetroPageScaffold(body: Text('child')),
        ),
      );
      await t.pumpAndSettle();
      if (hidden) {
        expect(back, findsNothing);
        await t.binding.handlePopRoute();
      } else {
        await t.tap(back);
      }
      await t.pumpAndSettle();
      expect(find.text('root'), findsOneWidget);
    }
  });
}
