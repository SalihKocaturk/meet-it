import 'package:easy_localization/easy_localization.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:meetit/core/constants/app_colors.dart';
import 'package:meetit/core/constants/emerald_palette.dart';
import 'package:meetit/core/utils/text_utils.dart';
import 'package:meetit/core/widgets/circular_avatar.dart';
import 'package:meetit/features/friends/models/user_friend_model.dart';
import 'package:meetit/features/match/providers/match_provider.dart';
import 'package:meetit/features/personality/models/personality_model.dart';

// ── Arkadaş Chip ─────────────────────────────────────────────────────────────

class FriendChip extends ConsumerWidget {
  final UserFriendModel friend;

  const FriendChip({super.key, required this.friend});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final selectedUid = ref.watch(selectedFriendUidProvider);
    final isSelected = selectedUid == friend.uid;

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () {
        if (isSelected) {
          ref.read(selectedFriendUidProvider.notifier).state = null;
        } else {
          ref.read(selectedFriendUidProvider.notifier).state = friend.uid;
        }
      },
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: isSelected
                  ? Border.all(color: Emerald.base, width: 2.5)
                  : null,
            ),
            child: CircularAvatar(
              name: friend.name,
              photoUrl: friend.photoUrl,
              radius: 28,
            ),
          ),
          SizedBox(height: 4),
          Text(
            titleCaseName(
              friend.name.split(' ').first,
              turkish: context.locale.languageCode == 'tr',
            ),
            style: TextStyle(
              fontSize: 11,
              color: isSelected
                  ? context.accentStrong
                  : context.colors.textSecondary,
              fontWeight: isSelected ? FontWeight.w600 : FontWeight.w400,
            ),
          ),
          if (friend.personalityProfile != null)
            Icon(
              friend.personalityProfile!.dominantType.iconsaxIcon,
              size: 13,
              // Koyu temada eski "hint" grisi neredeyse görünmüyordu
              color: isSelected
                  ? context.accentStrong
                  : context.isDarkTheme
                      ? Colors.white54
                      : context.colors.textSecondary,
            ),
        ],
      ),
    );
  }
}
