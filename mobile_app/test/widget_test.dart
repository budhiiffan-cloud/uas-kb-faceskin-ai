import 'package:flutter_test/flutter_test.dart';
import 'package:skin_face_detector/main.dart';

void main() {
  testWidgets('App renders main screen', (WidgetTester tester) async {
    await tester.pumpWidget(const SkinFaceDetectorApp());
    expect(find.text('FaceSkin AI'), findsOneWidget);
  });
}
