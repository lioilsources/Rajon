import '../core/map/world_data.dart';
import '../l10n/app_localizations.dart';

/// Player-facing role name (legend).
String roleName(AppLocalizations l, SiteRole r) => switch (r) {
  SiteRole.dispatch => l.roleDispatch,
  SiteRole.fuel => l.roleFuel,
  SiteRole.workshop => l.roleWorkshop,
  SiteRole.bistro => l.roleBistro,
  SiteRole.bar => l.roleBar,
  SiteRole.armory => l.roleArmory,
  SiteRole.harbour => l.roleHarbour,
  SiteRole.base => l.roleBase,
  SiteRole.police => l.rolePolice,
};

/// Fictional name of a site (plan §8.6), from l10n.
String siteName(AppLocalizations l, Site s) {
  final names = switch (s.role) {
    SiteRole.dispatch => [l.siteDispatch0, l.siteDispatch1, l.siteDispatch2],
    SiteRole.fuel => [l.siteFuel0, l.siteFuel1, l.siteFuel2, l.siteFuel3],
    SiteRole.workshop => [l.siteWorkshop0, l.siteWorkshop1, l.siteWorkshop2, l.siteWorkshop3],
    SiteRole.bistro => [l.siteBistro0, l.siteBistro1, l.siteBistro2, l.siteBistro3, l.siteBistro4, l.siteBistro5],
    SiteRole.bar => [l.siteBar0, l.siteBar1, l.siteBar2, l.siteBar3],
    SiteRole.armory => [l.siteArmory0, l.siteArmory1, l.siteArmory2],
    SiteRole.harbour => [l.siteHarbour0, l.siteHarbour1, l.siteHarbour2, l.siteHarbour3],
    SiteRole.base => [l.siteBase0, l.siteBase1, l.siteBase2, l.siteBase3],
    SiteRole.police => [l.sitePolice0, l.sitePolice1, l.sitePolice2, l.sitePolice3],
  };
  return names[s.index % names.length];
}

/// The district's name by its map id (M9a); an unknown id shows as it is.
String districtName(AppLocalizations l, String id) => switch (id) {
  'dejvice' => l.districtDejvice,
  'hanspaulka' => l.districtHanspaulka,
  'orechovka' => l.districtOrechovka,
  'sarka' => l.districtSarka,
  'lysolaje' => l.districtLysolaje,
  'baba' => l.districtBaba,
  'podbaba' => l.districtPodbaba,
  'podhori' => l.districtPodhori,
  'bubenec' => l.districtBubenec,
  'old_bubenec' => l.districtOldBubenec,
  _ => id,
};
