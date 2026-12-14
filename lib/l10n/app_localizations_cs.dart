// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Czech (`cs`).
class AppLocalizationsCs extends AppLocalizations {
  AppLocalizationsCs([String locale = 'cs']) : super(locale);

  @override
  String get appTitle => 'Rajón';

  @override
  String get titleKicker => 'HANSPAULKA';

  @override
  String get titleTagline => 'Vystup z auta, ber zakázky a naber partu. Čtvrť si to pamatuje.';

  @override
  String get playButton => 'Hrát';

  @override
  String get aboutButton => 'O hře';

  @override
  String get aboutTitle => 'O hře Rajón';

  @override
  String get aboutBody => 'Mapová data © přispěvatelé OpenStreetMap, k dispozici pod licencí Open Database License.';

  @override
  String get closeButton => 'Zavřít';

  @override
  String get backButton => 'Zpět';

  @override
  String debugOverlay(String fps, String stepMs, String drawMs) {
    return '$fps fps · krok $stepMs ms · kresba $drawMs ms';
  }

  @override
  String get loadingMap => 'Načítám mapu…';

  @override
  String get mapTitle => 'Mapa';

  @override
  String get mapButton => 'Mapa';

  @override
  String get osmAttribution => '© přispěvatelé OpenStreetMap';

  @override
  String get debugFly => 'Průlet';

  @override
  String debugMap(int tiles, int buildings) {
    return '$tiles dlaždic · $buildings budov';
  }

  @override
  String get settingsButton => 'Nastavení';

  @override
  String get settingsTitle => 'Nastavení';

  @override
  String get schemeLabel => 'Ovládání';

  @override
  String get schemeA => 'A: páčka a tlačítka';

  @override
  String get schemeB => 'B: dvě páčky';

  @override
  String get schemeHint => 'Rozhlédnutí: táhni prstem po mapě. Na klávesnici Shift a směr.';

  @override
  String get heightLabel => 'Výška domů';

  @override
  String heightValue(int percent) {
    return '$percent %';
  }

  @override
  String get heightHint => 'Jak vysoko se kreslí nejvyšší domy. Nižší ukáže víc ulice.';

  @override
  String get btnVehicle => 'Vůz';

  @override
  String get btnJump => 'Skok';

  @override
  String get btnDeck => 'Paluba';

  @override
  String get ammoNone => '–';

  @override
  String money(String amount) {
    return '$amount Kč';
  }

  @override
  String vehicleStatus(int hp, int fuel) {
    return 'HP $hp · palivo $fuel %';
  }

  @override
  String get vehCompact => 'Klíč';

  @override
  String get vehSedan => 'Dálka';

  @override
  String get vehTaxi => 'Štafeta';

  @override
  String get vehVan => 'Bedna';

  @override
  String get vehBus => 'Koráb';

  @override
  String get vehTruck => 'Valník';

  @override
  String get vehLorry => 'Tahoun';

  @override
  String get vehTankSmall => 'Mravenec';

  @override
  String get vehTankLarge => 'Ocel';

  @override
  String get vehBoat => 'Prám';

  @override
  String get vehFerry => 'Přívoz';

  @override
  String msgBoarded(String name) {
    return 'Nastoupil jsi: $name';
  }

  @override
  String get msgLeft => 'Vystoupil jsi';

  @override
  String get msgNoVehicle => 'Žádný vůz poblíž';

  @override
  String get msgDockFirst => 'Přistaň u břehu';

  @override
  String get msgSplash => 'Do vody ne';

  @override
  String get msgEmptyTank => 'Prázdná nádrž';

  @override
  String get msgOnDeck => 'Jsi na palubě';

  @override
  String get msgAtHelm => 'Jsi u kormidla';

  @override
  String get msgCarjacked => 'Řidič utekl, auto je tvoje.';

  @override
  String get weaponPistol => 'Pistole';

  @override
  String get weaponSmg => 'Samopal';

  @override
  String get weaponGrenade => 'Granáty';

  @override
  String get weaponRocket => 'Raketomet';

  @override
  String get weaponFlamer => 'Plamenomet';

  @override
  String get weaponMg => 'Kulomet';

  @override
  String get weaponCannon => 'Kanón';

  @override
  String get weaponVest => 'Vesta';

  @override
  String get btnFire => 'Pal';

  @override
  String get btnWeapon => 'Zbraň';

  @override
  String get btnMine => 'Mina';

  @override
  String get btnDrop => 'Vysadit';

  @override
  String msgNoAmmo(String weapon) {
    return 'Došly náboje: $weapon';
  }

  @override
  String get msgBurning => 'Hoří to! Vystup a uteč';

  @override
  String get msgCrewDown => 'Parťák padl';

  @override
  String get msgDied => 'Dostal jsi to. Zpátky na startu.';

  @override
  String get msgMineLimit => 'Už leží pět min';

  @override
  String msgPickedUp(String weapon) {
    return 'Sebráno: $weapon';
  }

  @override
  String get debugArmor => 'Pancíř';

  @override
  String get debugRepair => 'Oprava';

  @override
  String get debugCrew => '+ parťák';
}
