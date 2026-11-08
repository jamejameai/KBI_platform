import 'package:flutter/material.dart';
import '../theme/angkor_theme.dart';

/// ANGKOR Official Brand Logo Lockup
class AngkorLogo extends StatelessWidget {
  final double size;
  final bool showTagline;

  const AngkorLogo({
    super.key,
    this.size = 64,
    this.showTagline = true,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        // Official Stylized 'A' Logo Symbol
        ClipRRect(
          borderRadius: BorderRadius.circular(size * 0.22),
          child: Image.asset(
            'assets/images/angkor_logo.jpg',
            width: size,
            height: size,
            fit: BoxFit.cover,
            errorBuilder: (_, _, _) => Container(
              width: size,
              height: size,
              decoration: BoxDecoration(
                color: AngkorTheme.white,
                borderRadius: BorderRadius.circular(size * 0.22),
                border: Border.all(color: AngkorTheme.border),
              ),
              alignment: Alignment.center,
              child: Text(
                'A',
                style: TextStyle(
                  color: AngkorTheme.dark,
                  fontSize: size * 0.5,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 12),
        // Brand Name in Bold Sans
        Text(
          'ANGKOR',
          style: AngkorTheme.khmerTextTheme().titleLarge?.copyWith(
                color: AngkorTheme.dark,
                fontWeight: FontWeight.w700,
                fontSize: 22,
                letterSpacing: 2.0,
              ),
        ),
        if (showTagline) ...[
          const SizedBox(height: 4),
          Text(
            'CAMBODIA, CONNECTED.',
            style: AngkorTheme.khmerTextTheme().labelSmall?.copyWith(
                  color: AngkorTheme.gray,
                  fontSize: 10,
                  letterSpacing: 2.5,
                  fontWeight: FontWeight.w600,
                ),
          ),
        ],
      ],
    );
  }
}

/// Minimalist Rounded Light Gray Search Field
class AngkorSearchField extends StatelessWidget {
  final String hintText;
  final ValueChanged<String>? onChanged;
  final VoidCallback? onTap;

  const AngkorSearchField({
    super.key,
    this.hintText = 'Search anything...',
    this.onChanged,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 44,
      decoration: BoxDecoration(
        color: AngkorTheme.lightGray,
        borderRadius: BorderRadius.circular(14),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 14),
      child: Row(
        children: [
          const Icon(
            Icons.search,
            size: 20,
            color: AngkorTheme.gray,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: TextField(
              onChanged: onChanged,
              onTap: onTap,
              style: AngkorTheme.khmerTextTheme().bodyMedium?.copyWith(
                    color: AngkorTheme.dark,
                    fontSize: 14,
                  ),
              decoration: InputDecoration(
                hintText: hintText,
                hintStyle: AngkorTheme.khmerTextTheme().bodyMedium?.copyWith(
                      color: AngkorTheme.gray,
                      fontSize: 14,
                    ),
                border: InputBorder.none,
                isDense: true,
                contentPadding: EdgeInsets.zero,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Service Shortcut Squircle Button (Delivery, Ride, Bus, Stay)
class AngkorServiceShortcut extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool isActive;
  final VoidCallback onTap;

  const AngkorServiceShortcut({
    super.key,
    required this.icon,
    required this.label,
    required this.isActive,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 58,
            height: 58,
            decoration: BoxDecoration(
              color: AngkorTheme.white,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: isActive ? AngkorTheme.border : AngkorTheme.border,
                width: 1,
              ),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.02),
                  blurRadius: 4,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            child: Icon(
              icon,
              size: 22,
              color: AngkorTheme.dark,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            label,
            style: AngkorTheme.khmerTextTheme().labelSmall?.copyWith(
                  color: AngkorTheme.dark,
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                ),
          ),
        ],
      ),
    );
  }
}

/// Destination Photo Card
class AngkorDestinationCard extends StatelessWidget {
  final String imagePath;
  final String title;
  final String? subtitle;
  final double width;
  final double height;
  final VoidCallback? onTap;

  const AngkorDestinationCard({
    super.key,
    required this.imagePath,
    required this.title,
    this.subtitle,
    this.width = 150,
    this.height = 100,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: width,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(14),
          color: AngkorTheme.lightGray,
        ),
        clipBehavior: Clip.antiAlias,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Image.asset(
                imagePath,
                width: double.infinity,
                fit: BoxFit.cover,
                errorBuilder: (_, _, _) => Container(
                  color: AngkorTheme.lightGray,
                  alignment: Alignment.center,
                  child: const Icon(Icons.image_outlined, color: AngkorTheme.gray),
                ),
              ),
            ),
            if (title.isNotEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AngkorTheme.khmerTextTheme().labelSmall?.copyWith(
                            color: AngkorTheme.dark,
                            fontWeight: FontWeight.w600,
                            fontSize: 11,
                          ),
                    ),
                    if (subtitle != null)
                      Text(
                        subtitle!,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AngkorTheme.khmerTextTheme().labelSmall?.copyWith(
                              color: AngkorTheme.gray,
                              fontSize: 10,
                            ),
                      ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}
