import 'package:easy_localization/easy_localization.dart';
import 'package:material_ui/material_ui.dart';
import 'package:iconsax/iconsax.dart';
import 'package:meetit/core/constants/app_colors.dart';
import 'package:meetit/core/constants/emerald_palette.dart';

// ── Dil kodları — bayrak emojisi yerine sakin, küçük bir etiket ──────────────
const _trFlag = 'TR';
const _enFlag = 'EN';

/// Dil kodunu küçük, nötr bir etiket olarak çizer.
class _LangCode extends StatelessWidget {
  final String code;
  const _LangCode(this.code);

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 28,
      height: 20,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: context.colors.border),
      ),
      child: Text(
        code,
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w600,
          color: context.colors.textSecondary,
        ),
      ),
    );
  }
}

class LanguageSwitcher extends StatelessWidget {
  const LanguageSwitcher({super.key});

  @override
  Widget build(BuildContext context) {
    final isTurkish = context.locale.languageCode == 'tr';

    return GestureDetector(
      onTap: () => showLanguagePickerSheet(context),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _LangCode(isTurkish ? _trFlag : _enFlag),
          const SizedBox(width: 6),
          Text(
            isTurkish ? 'Türkçe' : 'English',
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: context.colors.textSecondary,
            ),
          ),
        ],
      ),
    );
  }
}

/// Auth sayfaları için tam genişlikli dil seçici kartı
class LanguageSwitcherCard extends StatelessWidget {
  const LanguageSwitcherCard({super.key});

  @override
  Widget build(BuildContext context) {
    final isTurkish = context.locale.languageCode == 'tr';

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24),
      child: GestureDetector(
        onTap: () => showLanguagePickerSheet(context),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          decoration: BoxDecoration(
            color: context.colors.card,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: context.colors.border, width: 1.2),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Bayrak
              _LangCode(isTurkish ? _trFlag : _enFlag),
              const SizedBox(width: 8),
              // Dil adı
              Text(
                isTurkish ? 'Türkçe' : 'English',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w500,
                  color: context.colors.textPrimary,
                ),
              ),
              const SizedBox(width: 8),
              // Dil değiştir ikonu
              Icon(Iconsax.global, color: Emerald.base, size: 16),
            ],
          ),
        ),
      ),
    );
  }
}

/// Bottom sheet dil seçici — temaya tam uyumlu
void showLanguagePickerSheet(BuildContext context) {
  showModalBottomSheet(
    context: context,
    backgroundColor: context.colors.card,
    useSafeArea: true,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (ctx) {
      return Padding(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // ── Tutamaç ─────────────────────────────────────────────────
            Center(
              child: Container(
                width: 40,
                height: 4,
                margin: const EdgeInsets.only(bottom: 20),
                decoration: BoxDecoration(
                  color: context.colors.border,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),

            // ── Başlık ──────────────────────────────────────────────────
            Row(
              children: [
                Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    color: Emerald.base.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Icon(Iconsax.global, color: Emerald.base, size: 18),
                ),
                const SizedBox(width: 12),
                Text(
                  'settings.language_select'.tr(),
                  style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w600,
                    color: context.colors.textPrimary,
                  ),
                ),
              ],
            ),

            const SizedBox(height: 20),

            // ── Türkçe ──────────────────────────────────────────────────
            _LangTile(
              flag: _trFlag,
              label: 'Türkçe',
              sublabel: 'Turkish',
              isSelected: context.locale.languageCode == 'tr',
              onTap: () {
                context.setLocale(const Locale('tr'));
                Navigator.pop(ctx);
              },
            ),

            const SizedBox(height: 10),

            // ── English ─────────────────────────────────────────────────
            _LangTile(
              flag: _enFlag,
              label: 'English',
              sublabel: 'İngilizce',
              isSelected: context.locale.languageCode == 'en',
              onTap: () {
                context.setLocale(const Locale('en'));
                Navigator.pop(ctx);
              },
            ),
          ],
        ),
      );
    },
  );
}

// ── Dil tile'ı ────────────────────────────────────────────────────────────────

class _LangTile extends StatelessWidget {
  final String flag;
  final String label;
  final String sublabel;
  final bool isSelected;
  final VoidCallback onTap;

  const _LangTile({
    required this.flag,
    required this.label,
    required this.sublabel,
    required this.isSelected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
        decoration: BoxDecoration(
          color: isSelected
              ? Emerald.base.withValues(alpha: 0.08)
              : context.colors.scaffold,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: isSelected ? Emerald.base : context.colors.border,
            width: isSelected ? 1.5 : 1,
          ),
        ),
        child: Row(
          children: [
            _LangCode(flag),
            const SizedBox(width: 16),
            // İsim + alt yazı
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    label,
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: isSelected
                          ? FontWeight.w600
                          : FontWeight.w500,
                      color: isSelected
                          ? context.accentStrong
                          : context.colors.textPrimary,
                    ),
                  ),
                  Text(
                    sublabel,
                    style: TextStyle(fontSize: 12, color: context.colors.hint),
                  ),
                ],
              ),
            ),
            // Seçim göstergesi — dolu yeşil daire + beyaz tik / boş halka
            _SelectDot(selected: isSelected),
          ],
        ),
      ),
    );
  }
}

class _SelectDot extends StatelessWidget {
  final bool selected;
  const _SelectDot({required this.selected});

  @override
  Widget build(BuildContext context) {
    const accent = Emerald.base;
    return AnimatedContainer(
      duration: const Duration(milliseconds: 220),
      curve: Curves.easeOutCubic,
      width: 24,
      height: 24,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: selected ? accent : Colors.transparent,
        border: Border.all(
          color: selected ? accent : context.colors.border,
          width: selected ? 0 : 1.8,
        ),
        boxShadow: selected
            ? [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.10),
                  blurRadius: 10,
                  offset: const Offset(0, 3),
                ),
              ]
            : null,
      ),
      child: AnimatedSwitcher(
        duration: const Duration(milliseconds: 180),
        transitionBuilder: (child, anim) =>
            ScaleTransition(scale: anim, child: child),
        child: selected
            ? const Icon(
                Icons.check_rounded,
                key: ValueKey('on'),
                size: 16,
                color: Colors.white,
              )
            : const SizedBox.shrink(key: ValueKey('off')),
      ),
    );
  }
}
