import 'package:easy_localization/easy_localization.dart';
import 'package:material_ui/material_ui.dart';
import 'package:iconsax/iconsax.dart';
import 'package:meetit/core/constants/app_colors.dart';

// ── Boş Arkadaş Kartı ────────────────────────────────────────────────────────

class EmptyFriendsCard extends StatelessWidget {
  const EmptyFriendsCard({super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: context.colors.card,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: context.colors.border),
      ),
      child: Row(
        children: [
          Icon(Iconsax.people, color: context.colors.hint),
          SizedBox(width: 12),
          Expanded(
            child: Text(
              'match.add_friend_hint'.tr(),
              style: TextStyle(color: context.colors.textSecondary, fontSize: 13),
            ),
          ),
        ],
      ),
    );
  }
}
