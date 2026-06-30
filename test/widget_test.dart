import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:travel_guide/main.dart';

void main() {
  testWidgets('shows the travel guide map shell', (tester) async {
    SharedPreferences.setMockInitialValues({});

    await tester.pumpWidget(
      TravelGuideApp(
        mapBuilder: (context, markers, onMapTap) {
          return GestureDetector(
            onTap: () => onMapTap(const LatLng(32.0853, 34.7818)),
            child: const ColoredBox(
              color: Color(0xFFDDE8E4),
              child: Center(child: Text('Map test surface')),
            ),
          );
        },
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Travel Guide'), findsOneWidget);
    expect(find.text('Tap the map to save a travel note.'), findsOneWidget);
    expect(find.text('Map test surface'), findsOneWidget);
  });
}
