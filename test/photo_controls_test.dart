import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:metro_ui/widgets/photo_grid.dart';
import 'package:metro_ui/widgets/photo_viewer.dart';
import 'package:metro_ui/widgets/wp7_startup_animation.dart';

void main() {
  Widget host(Widget child) => Directionality(
    textDirection: TextDirection.ltr,
    child: MediaQuery(
      data: const MediaQueryData(size: Size(384, 640)),
      child: Center(child: SizedBox(width: 384, height: 580, child: child)),
    ),
  );
  testWidgets('WP8 grid presets preserve design widths and spacing', (t) async {
    const cell = SizedBox(key: ValueKey('cell'));
    for (final (grid, side) in [
      (const MetroPhotoGrid(children: [cell, SizedBox()]), 99),
      (const MetroPhotoGrid.albums(children: [cell, SizedBox()]), 210),
      (const MetroPhotoGrid.favorites(children: [cell, SizedBox()]), 173),
    ]) {
      await t.pumpWidget(host(grid));
      expect(t.getSize(find.byWidget(cell)).width, closeTo(side * .8, .001));
      final boxes = find.descendant(
        of: find.byType(Wrap),
        matching: find.byType(SizedBox),
      );
      expect(
        t.getTopLeft(boxes.at(2)).dx - t.getTopRight(boxes.first).dx,
        closeTo(9.6, .001),
      );
    }
  });
  testWidgets('Photo selection uses the package asset outside MetroApp', (
    t,
  ) async {
    var taps = 0;
    await t.pumpWidget(
      host(
        MetroPhotoTile(
          image: const AssetImage(
            'assets/photo_check.png',
            package: 'metro_ui',
          ),
          onTap: () => taps++,
          selecting: true,
          selected: true,
        ),
      ),
    );
    await t.pumpAndSettle();
    expect(find.byType(Image), findsNWidgets(2));
    await t.tap(find.byType(MetroPhotoTile));
    await t.pumpAndSettle();
    expect(taps, 1);
  });
  testWidgets('Standalone viewer uses supplied sizes and notifies the host', (
    t,
  ) async {
    final key = GlobalKey<MetroPhotoViewerState>();
    final changes = <int>[];
    final sizes = <int>[];
    await t.pumpWidget(
      host(
        MetroPhotoViewer(
          key: key,
          itemCount: 3,
          initialIndex: 1,
          itemSize: (i) {
            sizes.add(i);
            return const Size(400, 800);
          },
          itemBuilder: (_, i) => Text('item $i'),
          onChanged: changes.add,
        ),
      ),
    );
    await t.drag(find.byType(MetroPhotoViewer), const Offset(-200, 0));
    await t.pumpAndSettle();
    expect(changes, [2]);
    await t.tap(find.byType(MetroPhotoViewer));
    await t.pump(const Duration(milliseconds: 80));
    await t.tap(find.byType(MetroPhotoViewer));
    await t.pumpAndSettle();
    expect(sizes.last, 2);
    expect(key.currentState!.scale, 2);
    expect(key.currentState!.restoreFit(), isTrue);
    await t.pumpAndSettle();
    expect(key.currentState!.restoreFit(), isFalse);
  });
  testWidgets('Custom startup layers and custom exit time need no routes', (
    t,
  ) async {
    var completed = 0;
    await t.pumpWidget(
      host(
        Wp7StartupAnimation(
          exitAfter: const Duration(milliseconds: 1800),
          layerBuilder: (_, layer, scale) => Positioned(
            left: 20 * scale,
            top: 100 * scale,
            child: Text(layer.name),
          ),
          onCompleted: () => completed++,
        ),
      ),
    );
    await t.pump(const Duration(milliseconds: 450));
    final alpha = t.widget<Opacity>(
      find
          .ancestor(of: find.text('subtitle'), matching: find.byType(Opacity))
          .first,
    );
    expect(alpha.opacity, closeTo(.25, .001));
    await t.pump(const Duration(milliseconds: 1516));
    expect(completed, 0);
    // AnimationController completes on the first frame past its duration.
    await t.pump(const Duration(milliseconds: 2));
    expect(completed, 1);
  });
}
