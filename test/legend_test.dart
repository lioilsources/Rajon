import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rajon/core/map/world_data.dart';
import 'package:rajon/game/site_style.dart';
import 'package:rajon/l10n/app_localizations.dart';
import 'package:rajon/ui/map_view.dart';

void main() {
  testWidgets('the legend shows every role with the icon and colour the map uses', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        locale: Locale('cs'),
        home: Scaffold(body: MapLegend()),
      ),
    );
    final icons = <IconData>{};
    for (final r in SiteRole.values) {
      final badge = find.byKey(Key('legend_${r.name}'));
      expect(badge, findsOneWidget);
      final avatar = tester.widget<CircleAvatar>(badge);
      expect(avatar.backgroundColor, SiteStyle.colour(r));
      final icon = tester.widget<Icon>(find.descendant(of: badge, matching: find.byType(Icon)));
      expect(icon.icon, SiteStyle.icon(r));
      icons.add(icon.icon!);
    }
    // Each role has its own icon.
    expect(icons, hasLength(SiteRole.values.length));
    expect(find.text('Benzín'), findsOneWidget);
  });

  testWidgets('the legend switches the districts layer when the map has it', (tester) async {
    bool? shown;
    Widget app(bool? districts) => MaterialApp(
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      locale: const Locale('cs'),
      home: Scaffold(
        body: MapLegend(districts: districts, onDistricts: (v) => shown = v),
      ),
    );
    await tester.pumpWidget(app(null));
    expect(find.byKey(const Key('districtsSwitch')), findsNothing);
    await tester.pumpWidget(app(true));
    expect(find.text('Čtvrti'), findsOneWidget);
    await tester.tap(find.byKey(const Key('districtsSwitch')));
    expect(shown, isFalse);
  });
}
