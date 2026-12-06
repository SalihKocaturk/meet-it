import 'package:flutter_test/flutter_test.dart';
import 'package:meetit/features/personality/character_preview_page.dart';
import 'package:meetit/features/personality/widgets/personality_character.dart';

import 'helpers/test_app.dart';

void main() {
  testWidgets('temel UI smoke testi: CharacterPreviewPage hatasız açılır', (
    tester,
  ) async {
    await pumpTestApp(tester, const CharacterPreviewPage());
    await pumpFor(tester, const Duration(milliseconds: 400));

    expect(find.byType(PersonalityCharacterWidget), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
