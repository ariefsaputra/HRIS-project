import 'package:material_ui/material_ui.dart';
import 'package:absensi/core/theme/app_icons.dart';

import '../theme/app_colors.dart';
import '../theme/app_radius.dart';
import '../theme/app_shadows.dart';
import '../theme/app_typography.dart';
import 'brand_swoosh.dart';

/// Judul besar dan penjelasan di awal halaman.
class PageIntro extends StatelessWidget {
  final String title;
  final String description;

  const PageIntro({super.key, required this.title, required this.description});

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(title, style: AppTypography.pageTitle),
      const SizedBox(height: 7),
      Text(
        description,
        style: const TextStyle(
          color: AppColors.textSecondary,
          fontSize: 13,
          height: 1.5,
        ),
      ),
    ],
  );
}

class SectionTitle extends StatelessWidget {
  final String title;
  final String? subtitle;

  const SectionTitle(this.title, {super.key, this.subtitle});

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(title, style: AppTypography.sectionTitle),
      if (subtitle != null) ...[
        const SizedBox(height: 4),
        Text(subtitle!, style: AppTypography.caption),
      ],
    ],
  );
}

/// Kartu hijau penanda perusahaan yang datanya sedang dibuka.
class CompanyBanner extends StatelessWidget {
  final String name;

  const CompanyBanner(this.name, {super.key});

  @override
  Widget build(BuildContext context) => BrandCard(
    child: Row(
      children: [
        const _GlassIcon(AppIcons.apartmentRounded),
        const SizedBox(width: 12),
        Expanded(
          child: _BrandText(label: 'PERUSAHAAN', value: name),
        ),
      ],
    ),
  );
}

/// Kartu hijau penanda akun yang sedang masuk.
class AccountBanner extends StatelessWidget {
  final String name;

  const AccountBanner(this.name, {super.key});

  @override
  Widget build(BuildContext context) => BrandCard(
    child: Row(
      children: [
        const _GlassIcon(AppIcons.personOutlineRounded),
        const SizedBox(width: 12),
        Expanded(
          child: _BrandText(label: 'AKUN ANDA', value: name),
        ),
      ],
    ),
  );
}

class BrandCard extends StatelessWidget {
  final Widget child;

  const BrandCard({super.key, required this.child});

  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    decoration: const BoxDecoration(
      borderRadius: AppRadius.card,
      boxShadow: AppShadows.raised,
    ),
    child: ClipRRect(
      borderRadius: AppRadius.card,
      child: BrandSwoosh(
        child: Padding(padding: const EdgeInsets.all(18), child: child),
      ),
    ),
  );
}

class _GlassIcon extends StatelessWidget {
  final IconData icon;

  const _GlassIcon(this.icon);

  @override
  Widget build(BuildContext context) => Container(
    width: 46,
    height: 46,
    decoration: BoxDecoration(
      color: Colors.white.withValues(alpha: 0.13),
      borderRadius: AppRadius.tile,
      border: Border.all(color: Colors.white.withValues(alpha: 0.14)),
    ),
    child: Icon(icon, color: Colors.white),
  );
}

class _BrandText extends StatelessWidget {
  final String label;
  final String value;

  const _BrandText({required this.label, required this.value});

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        label,
        style: const TextStyle(
          color: AppColors.goldLight,
          fontSize: 10,
          fontWeight: FontWeight.w700,
          letterSpacing: 1.2,
        ),
      ),
      const SizedBox(height: 5),
      Text(
        value,
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
        style: const TextStyle(
          fontFamily: AppTypography.headingFont,
          color: Colors.white,
          fontSize: 17,
          fontWeight: FontWeight.w700,
          height: 1.3,
        ),
      ),
    ],
  );
}

/// Jumlah data, perpindahan halaman, dan muat ulang di akhir daftar.
class ListPager extends StatelessWidget {
  final String summary;
  final int page;
  final int lastPage;
  final ValueChanged<int> onPage;
  final VoidCallback onReload;

  const ListPager({
    super.key,
    required this.summary,
    required this.page,
    required this.lastPage,
    required this.onPage,
    required this.onReload,
  });

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      const SizedBox(height: 4),
      Wrap(
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          Text('$summary · Halaman $page', style: AppTypography.caption),
          Wrap(
            children: [
              TextButton(
                onPressed: page > 1 ? () => onPage(page - 1) : null,
                child: const Text('Sebelumnya'),
              ),
              TextButton(
                onPressed: page < lastPage ? () => onPage(page + 1) : null,
                child: const Text('Berikutnya'),
              ),
            ],
          ),
        ],
      ),
      TextButton.icon(
        onPressed: onReload,
        icon: const Icon(AppIcons.refreshRounded),
        label: const Text('Muat ulang'),
      ),
    ],
  );
}
