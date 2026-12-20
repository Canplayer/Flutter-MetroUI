import 'package:flutter/material.dart' show Theme, Colors;
import 'package:flutter/widgets.dart';

import '../metro_theme_extensions.dart';
import '../uix_metrics.dart';
import '../uix_typography.dart';
import 'tile.dart';
import 'uix_text.dart';

/// Alphabet layout of UIXMobile!List.uix!GroupSelector. The caller supplies
/// localized labels in display order, including groups without any items.
class GroupSelector extends StatelessWidget {
  const GroupSelector({
    super.key,
    required this.labels,
    required this.available,
    required this.onSelected,
  });
  final List<String> labels;
  final Set<String> available;
  final ValueChanged<String> onSelected;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final contrast = MetroSystemThemeData.of(context).highContrast;
    // GroupSelectorAlphabetReferenceSize includes the inter-item spacing.
    return GridView.extent(
      maxCrossAxisExtent: 111 * uixScale,
      padding: const EdgeInsets.all(24 * uixScale),
      crossAxisSpacing: 12 * uixScale,
      mainAxisSpacing: 12 * uixScale,
      children: [
        for (final label in labels)
          Tile(
            onTap: available.contains(label) ? () => onSelected(label) : null,
            child: ColoredBox(
              color: available.contains(label)
                  ? scheme.primary
                  : theme.disabledColor,
              child: Padding(
                padding: const EdgeInsets.only(
                  left: 12 * uixScale,
                  bottom: 12 * uixScale,
                ),
                child: Align(
                  alignment: Alignment.bottomLeft,
                  child: UixText(
                    label,
                    boundsType: UixTextBounds.tight,
                    maxLines: 1,
                    style: TextStyle(
                      color: contrast
                          ? scheme.onSurface
                          : available.contains(label)
                          ? Colors.white
                          : scheme.onSurface.withValues(alpha: .45),
                      fontSize: uixFontSize(36),
                      fontWeight: UixFontWeight.semiBold,
                    ),
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}
