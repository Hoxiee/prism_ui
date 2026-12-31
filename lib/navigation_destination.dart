import 'package:prism_ui/icons/icons.dart';

/// Where a tab leads, on the dock, the bar or the sidebar.
class NavigationDestination {
  const NavigationDestination({
    required this.glyph,
    required this.label,
    this.id,
    this.group = 0,
  });

  final Glyph glyph;
  final String label;
  final Object? id;
  final int group;

  Object get identity => id ?? glyph;
}
