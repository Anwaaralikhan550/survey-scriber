// Client 15 Dec 2026: "This should have default Surveyor name from the user profile, so that you do not type every use.
// Unknown (Surveyor) - 14 December 2026 - Role Surveyor/Inspector/Other."
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:survey_scriber/features/auth/domain/entities/user.dart';
import 'package:survey_scriber/features/auth/presentation/providers/auth_notifier.dart';
import 'package:survey_scriber/features/auth/presentation/providers/auth_state.dart';
import 'package:survey_scriber/features/signature/domain/entities/signature_item.dart';
import 'package:survey_scriber/features/signature/presentation/pages/signature_capture_page.dart';

class _Auth extends StateNotifier<AuthState> with Mock implements AuthNotifier {
  _Auth(User? user) : super(AuthState(status: AuthStatus.authenticated, user: user));
}

const _surveyor = User(id: 'u1', email: 'a@b.co', firstName: 'Anna', lastName: 'Surveyor');

Future<void> _open(WidgetTester t, {User? user = _surveyor, String? name, String? role}) async {
  await t.pumpWidget(ProviderScope(
    key: UniqueKey(),
    overrides: [authNotifierProvider.overrideWith((ref) => _Auth(user))],
    child: MaterialApp(home: SignatureCapturePage(surveyId: 's1', initialSignerName: name, initialSignerRole: role)),
  ));
  await t.pumpAndSettle();
}

String _nameBox(WidgetTester t) => t.widget<TextField>(find.byType(TextField).first).controller!.text;

void main() {
  test('roles: Surveyor, Inspector and Other come first, the others stay', () {
    expect(SignerRoles.all.take(3), ['Surveyor', 'Inspector', 'Other']);
    expect(SignerRoles.all, containsAll(['Client', 'Witness', 'Property Owner', 'Tenant', 'Contractor']));
  });

  testWidgets('the name box starts with the name of the logged-in user and the role is Surveyor', (t) async {
    await _open(t);
    expect(_nameBox(t), 'Anna Surveyor');
    expect(find.text('Surveyor'), findsWidgets);
  });

  testWidgets('a name given by the caller wins; no profile leaves the box empty', (t) async {
    await _open(t, name: 'Mr Client', role: SignerRoles.client);
    expect(_nameBox(t), 'Mr Client');
    await _open(t, user: null);
    expect(_nameBox(t), '');
  });
}
