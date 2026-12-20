// Client 15 Dec 2026: "Creating Booking - Property Type / Other does not have a text input box" (create form).
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:survey_scriber/features/surveys/presentation/pages/create_survey_page.dart';
import 'package:survey_scriber/features/surveys/presentation/providers/create_survey_provider.dart';
import 'package:survey_scriber/shared/domain/entities/survey.dart';

void main() {
  group('CreateSurveyState.propertyTypeText', () {
    test('a listed type is kept, Other is worded by the typed words', () {
      expect(const CreateSurveyState(propertyType: 'Bungalow', propertyTypeOther: 'ignored').propertyTypeText, 'Bungalow');
      expect(const CreateSurveyState(propertyType: 'Other', propertyTypeOther: '  Windmill ').propertyTypeText, 'Windmill');
      expect(const CreateSurveyState(propertyType: 'Other').propertyTypeText, 'Other');
      expect(CreateSurveyState(propertyType: 'Other', propertyTypeOther: 'x' * 80).propertyTypeText.length, 50);
    });
  });

  testWidgets('choosing Other shows a text box; the typed words reach the state; another type hides it', (t) async {
    late WidgetRef captured;
    await t.pumpWidget(ProviderScope(
      child: MaterialApp(
        home: Consumer(builder: (c, ref, _) {
          captured = ref;
          return const CreateSurveyPage(initialType: SurveyType.inspection);
        }),
      ),
    ));
    await t.pumpAndSettle();

    final dropdown = find.byWidgetPredicate((w) => w is DropdownButtonFormField<String> && w.decoration.labelText == 'Property Type');
    await t.scrollUntilVisible(dropdown, 200, scrollable: find.byType(Scrollable).first);
    expect(find.text('Other property type'), findsNothing);

    await t.tap(dropdown);
    await t.pumpAndSettle();
    await t.tap(find.text('Other').last);
    await t.pumpAndSettle();
    expect(find.text('Other property type'), findsOneWidget);
    expect(captured.read(createSurveyProvider).propertyTypeText, 'Other');

    await t.enterText(find.widgetWithText(TextFormField, 'Other property type'), 'Windmill conversion');
    await t.pumpAndSettle();
    expect(captured.read(createSurveyProvider).propertyType, 'Other');
    expect(captured.read(createSurveyProvider).propertyTypeText, 'Windmill conversion');

    await t.tap(dropdown);
    await t.pumpAndSettle();
    await t.tap(find.text('Bungalow').last);
    await t.pumpAndSettle();
    expect(find.text('Other property type'), findsNothing);
    expect(captured.read(createSurveyProvider).propertyTypeText, 'Bungalow');
  });
}
