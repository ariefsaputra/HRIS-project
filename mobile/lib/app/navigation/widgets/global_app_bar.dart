import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:absensi/core/theme/app_icons.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_typography.dart';

class GlobalAppBar extends StatelessWidget implements PreferredSizeWidget {
  final VoidCallback onMenuPressed;
  final VoidCallback? onBackPressed;
  final String? title;

  /// Bila diisi, app bar tampil hijau (untuk dashboard) dengan nama perusahaan.
  final String? companyName;
  final bool compact;
  final bool? centerTitle;

  const GlobalAppBar({
    super.key,
    required this.onMenuPressed,
    this.onBackPressed,
    this.title,
    this.companyName,
    this.compact = false,
    this.centerTitle,
  });

  static const Color forestGreen = Color(0xFF174E40);
  static const Color warmIvory = Color(0xFFF7F5EE);

  @override
  Size get preferredSize => Size.fromHeight(compact ? 60 : 76);

  @override
  Widget build(BuildContext context) {
    final onDark = companyName != null;
    return AppBar(
      toolbarHeight: compact ? 60 : 76,
      backgroundColor: onDark ? AppColors.primary : warmIvory,
      foregroundColor: onDark ? Colors.white : forestGreen,
      centerTitle: centerTitle ?? (onDark && title != null),
      systemOverlayStyle: onDark ? SystemUiOverlayStyle.light : null,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0,
      leadingWidth: 58,
      leading: onBackPressed == null
          ? IconButton(
              tooltip: 'Menu',
              onPressed: onMenuPressed,
              icon: const Icon(AppIcons.menuRounded, size: 30),
            )
          : BackButton(onPressed: onBackPressed),
      titleSpacing: 4,
      title: title != null
          ? Text(
              title!,
              style: onDark
                  ? const TextStyle(
                      fontFamily: AppTypography.headingFont,
                      fontSize: 20,
                      fontWeight: FontWeight.w700,
                    )
                  : null,
            )
          : onDark
          ? Row(
              children: [
                Icon(AppIcons.apartmentRounded, size: compact ? 24 : 28),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    companyName!,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontFamily: AppTypography.headingFont,
                      fontSize: compact ? 16 : 19,
                      fontWeight: FontWeight.w700,
                      color: Colors.white,
                    ),
                  ),
                ),
              ],
            )
          : FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Image.asset(
                    'assets/images/orvanta_logo.png',
                    width: 46,
                    height: 46,
                    fit: BoxFit.contain,
                  ),
                  const SizedBox(width: 7),
                  const Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        'ORVANTA',
                        style: TextStyle(
                          fontSize: 20,
                          height: 1.1,
                          letterSpacing: 0.5,
                          fontWeight: FontWeight.w800,
                          color: forestGreen,
                        ),
                      ),
                      SizedBox(height: 3),
                      Text(
                        'H R I S',
                        style: TextStyle(
                          fontSize: 10,
                          letterSpacing: 3,
                          fontWeight: FontWeight.w700,
                          color: Color(0xFFC5A85D),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
      actions: [
        const Padding(
          padding: EdgeInsets.only(right: 14),
          child: _NotificationMenu(),
        ),
      ],
    );
  }
}

class _NotificationMenu extends StatefulWidget {
  const _NotificationMenu();

  @override
  State<_NotificationMenu> createState() => _NotificationMenuState();
}

class _NotificationMenuState extends State<_NotificationMenu> {
  final _anchorKey = GlobalKey();
  final _tipKey = GlobalKey();

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final padding = MediaQuery.paddingOf(context);
    final width = (size.width - 32).clamp(0.0, 320.0);
    final maxHeight = (size.height - padding.vertical - 100).clamp(0.0, 360.0);

    return MenuAnchor(
      style: MenuStyle(
        backgroundColor: const WidgetStatePropertyAll(Colors.transparent),
        padding: const WidgetStatePropertyAll(EdgeInsets.zero),
        elevation: const WidgetStatePropertyAll(0),
        maximumSize: WidgetStatePropertyAll(Size(width, maxHeight)),
      ),
      menuChildren: [
        SizedBox(
          key: const ValueKey('notification-dropdown'),
          width: width,
          child: Stack(
            children: [
              Padding(
                padding: const EdgeInsets.only(top: 10),
                child: Container(
                  padding: const EdgeInsets.all(18),
                  decoration: BoxDecoration(
                    color: AppColors.surface,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: AppColors.border),
                    boxShadow: [
                      BoxShadow(
                        color: AppColors.primary.withValues(alpha: 0.12),
                        blurRadius: 18,
                        offset: const Offset(0, 6),
                      ),
                    ],
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Notifikasi',
                        style: TextStyle(
                          fontFamily: AppTypography.headingFont,
                          color: AppColors.textPrimary,
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 4),
                      const Text(
                        'Informasi terbaru untuk Anda.',
                        style: TextStyle(
                          color: AppColors.textSecondary,
                          fontSize: 12,
                          height: 1.4,
                        ),
                      ),
                      const SizedBox(height: 16),
                      const Divider(height: 1, color: AppColors.border),
                      const SizedBox(height: 18),
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Container(
                            width: 42,
                            height: 42,
                            decoration: BoxDecoration(
                              color: const Color(0xFFEDF6F0),
                              borderRadius: BorderRadius.circular(14),
                            ),
                            child: const Icon(
                              AppIcons.notificationsNoneRounded,
                              color: AppColors.primary,
                              size: 22,
                            ),
                          ),
                          const SizedBox(width: 12),
                          const Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Notifikasi belum terhubung',
                                  style: TextStyle(
                                    fontFamily: AppTypography.headingFont,
                                    color: AppColors.textPrimary,
                                    fontSize: 13,
                                    fontWeight: FontWeight.w700,
                                    height: 1.4,
                                  ),
                                ),
                                SizedBox(height: 5),
                                Text(
                                  'Notifikasi akan tersedia setelah integrasi '
                                  'dengan sistem selesai.',
                                  style: TextStyle(
                                    color: AppColors.textSecondary,
                                    fontSize: 12,
                                    height: 1.5,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              Positioned(
                top: 0,
                left: 0,
                right: 0,
                height: 12,
                child: IgnorePointer(
                  key: const ValueKey('notification-bubble-tip'),
                  child: CustomPaint(
                    key: _tipKey,
                    painter: _BubbleTipPainter(
                      anchorKey: _anchorKey,
                      tipKey: _tipKey,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
      builder: (context, controller, child) {
        return IconButton(
          key: _anchorKey,
          tooltip: 'Notifikasi',
          onPressed: () {
            if (controller.isOpen) {
              controller.close();
            } else {
              controller.open();
            }
          },
          icon: const Icon(AppIcons.notificationsNoneRounded, size: 29),
        );
      },
    );
  }
}

class _BubbleTipPainter extends CustomPainter {
  final GlobalKey anchorKey;
  final GlobalKey tipKey;

  const _BubbleTipPainter({required this.anchorKey, required this.tipKey});

  @override
  void paint(Canvas canvas, Size size) {
    final anchor = anchorKey.currentContext?.findRenderObject();
    final tip = tipKey.currentContext?.findRenderObject();
    var center = size.width / 2;
    if (anchor is RenderBox && tip is RenderBox && anchor.hasSize) {
      final anchorCenter = anchor.localToGlobal(
        Offset(anchor.size.width / 2, anchor.size.height),
      );
      center = tip.globalToLocal(anchorCenter).dx;
    }
    if (size.width >= 40) {
      center = center.clamp(20.0, size.width - 20);
    } else {
      center = size.width / 2;
    }

    final fill = Path()
      ..moveTo(center - 10, 11)
      ..lineTo(center, 1)
      ..lineTo(center + 10, 11)
      ..close();
    canvas.drawPath(fill, Paint()..color = AppColors.surface);
    final outline = Path()
      ..moveTo(center - 10, 11)
      ..lineTo(center, 1)
      ..lineTo(center + 10, 11);
    canvas.drawPath(
      outline,
      Paint()
        ..color = AppColors.border
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1,
    );
  }

  @override
  bool shouldRepaint(covariant _BubbleTipPainter oldDelegate) => true;
}
