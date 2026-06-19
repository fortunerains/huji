import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

class ClipAppleStyle {
  ClipAppleStyle._();

  static const Color pageBackground = Color(0xFFF2F2F7);
  static const Color sectionBackground = Colors.white;
  static const Color separator = Color(0xFFE5E5EA);
  static const Color primaryBlue = Color(0xFF007AFF);
  static const Color green = Color(0xFF34C759);
  static const Color orange = Color(0xFFFF9500);
  static const Color purple = Color(0xFFAF52DE);
  static const Color label = Color(0xFF1C1C1E);
  static const Color secondaryLabel = Color(0xFF6E6E73);
  static const Color tertiaryLabel = Color(0xFF8E8E93);

  static const BorderRadius sectionRadius = BorderRadius.all(
    Radius.circular(14),
  );

  static const TextStyle largeTitleStyle = TextStyle(
    color: label,
    fontSize: 30,
    fontWeight: FontWeight.w700,
    height: 1.1,
  );

  static const TextStyle headlineStyle = TextStyle(
    color: label,
    fontSize: 17,
    fontWeight: FontWeight.w600,
  );

  static const TextStyle bodyStyle = TextStyle(
    color: label,
    fontSize: 15,
    height: 1.25,
  );

  static const TextStyle captionStyle = TextStyle(
    color: secondaryLabel,
    fontSize: 13,
    height: 1.25,
  );
}

class IosGroupedSection extends StatelessWidget {
  final String? title;
  final List<Widget> children;
  final EdgeInsetsGeometry margin;
  final String? footer;

  const IosGroupedSection({
    super.key,
    this.title,
    required this.children,
    this.footer,
    this.margin = const EdgeInsets.fromLTRB(16, 0, 16, 20),
  });

  @override
  Widget build(BuildContext context) {
    if (children.isEmpty) {
      return const SizedBox.shrink();
    }

    return Padding(
      padding: margin,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (title != null) ...[
            Padding(
              padding: const EdgeInsets.fromLTRB(4, 0, 4, 8),
              child: Text(
                title!,
                style: ClipAppleStyle.captionStyle.copyWith(
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
          DecoratedBox(
            decoration: BoxDecoration(
              color: ClipAppleStyle.sectionBackground,
              borderRadius: ClipAppleStyle.sectionRadius,
              border: Border.all(color: ClipAppleStyle.separator),
            ),
            child: ClipRRect(
              borderRadius: ClipAppleStyle.sectionRadius,
              child: Column(children: _withDividers(children)),
            ),
          ),
          if (footer != null) ...[
            const SizedBox(height: 8),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: Text(footer!, style: ClipAppleStyle.captionStyle),
            ),
          ],
        ],
      ),
    );
  }

  List<Widget> _withDividers(List<Widget> source) {
    final result = <Widget>[];
    for (var i = 0; i < source.length; i++) {
      result.add(source[i]);
      if (i != source.length - 1) {
        result.add(
          const Padding(
            padding: EdgeInsets.only(left: 72),
            child: Divider(
              height: 1,
              thickness: 0.5,
              color: ClipAppleStyle.separator,
            ),
          ),
        );
      }
    }
    return result;
  }
}

class IosIconBadge extends StatelessWidget {
  final IconData icon;
  final Color color;

  const IosIconBadge({super.key, required this.icon, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 36,
      height: 36,
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(9),
      ),
      child: Icon(icon, color: Colors.white, size: 20),
    );
  }
}

class IosNavigationTile extends StatelessWidget {
  final IconData icon;
  final Color color;
  final String title;
  final String subtitle;
  final String? description;
  final List<String> tags;
  final VoidCallback onTap;

  const IosNavigationTile({
    super.key,
    required this.icon,
    required this.color,
    required this.title,
    required this.subtitle,
    this.description,
    this.tags = const [],
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return CupertinoButton(
      padding: EdgeInsets.zero,
      minimumSize: Size.zero,
      onPressed: onTap,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 14, 12, 14),
        child: Row(
          children: [
            IosIconBadge(icon: icon, color: color),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: ClipAppleStyle.headlineStyle),
                  const SizedBox(height: 3),
                  Text(subtitle, style: ClipAppleStyle.captionStyle),
                  if (description != null) ...[
                    const SizedBox(height: 8),
                    Text(description!, style: ClipAppleStyle.captionStyle),
                  ],
                  if (tags.isNotEmpty) ...[
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: tags
                          .map(
                            (tag) => Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: color.withValues(alpha: 0.12),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Text(
                                tag,
                                style: TextStyle(
                                  color: color,
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          )
                          .toList(),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(width: 8),
            const Icon(
              CupertinoIcons.chevron_forward,
              color: ClipAppleStyle.tertiaryLabel,
              size: 18,
            ),
          ],
        ),
      ),
    );
  }
}
