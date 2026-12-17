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

  @override
  String get roleDispatch => 'Dispečink';

  @override
  String get siteDispatch0 => 'Dispečink Anténa';

  @override
  String get siteDispatch1 => 'Dispečink Vývěska';

  @override
  String get siteDispatch2 => 'Dispečink Hlásná';

  @override
  String get roleFuel => 'Benzín';

  @override
  String get siteFuel0 => 'Benzín U Pumpy';

  @override
  String get siteFuel1 => 'Benzín Kanystr';

  @override
  String get siteFuel2 => 'Benzín Rychlík';

  @override
  String get siteFuel3 => 'Benzín Na Kopci';

  @override
  String get roleWorkshop => 'Dílna';

  @override
  String get siteWorkshop0 => 'Dílna Zvedák';

  @override
  String get siteWorkshop1 => 'Dílna Klíč';

  @override
  String get siteWorkshop2 => 'Dílna Plech';

  @override
  String get siteWorkshop3 => 'Dílna U Vrat';

  @override
  String get roleBistro => 'Bistro';

  @override
  String get siteBistro0 => 'Bistro Řízek';

  @override
  String get siteBistro1 => 'Bistro Kapsa';

  @override
  String get siteBistro2 => 'Bistro Na Rohu';

  @override
  String get siteBistro3 => 'Bistro Kastrol';

  @override
  String get siteBistro4 => 'Bistro Pod Babou';

  @override
  String get siteBistro5 => 'Bistro Párek';

  @override
  String get roleBar => 'Bar Posádka';

  @override
  String get siteBar0 => 'Posádka Kotva';

  @override
  String get siteBar1 => 'Posádka Neon';

  @override
  String get siteBar2 => 'Posádka Sud';

  @override
  String get siteBar3 => 'Posádka Lodník';

  @override
  String get roleArmory => 'Zbrojnice';

  @override
  String get siteArmory0 => 'Zbrojnice Mříž';

  @override
  String get siteArmory1 => 'Zbrojnice Výloha';

  @override
  String get siteArmory2 => 'Zbrojnice Pojistka';

  @override
  String get roleHarbour => 'Přístav';

  @override
  String get siteHarbour0 => 'Přístav Proud';

  @override
  String get siteHarbour1 => 'Přístav Lávka';

  @override
  String get siteHarbour2 => 'Přístav Vlnka';

  @override
  String get siteHarbour3 => 'Přístav Kotviště';

  @override
  String get mapLegend => 'Legenda';

  @override
  String get itemFood => 'Teplé jídlo (+40 zdraví)';

  @override
  String get itemVest => 'Vesta';

  @override
  String itemAmmo(String weapon) {
    return 'Náboje: $weapon';
  }

  @override
  String get itemRefuel => 'Natankovat plnou';

  @override
  String get itemRepair => 'Oprava';

  @override
  String get itemPlate => 'Pancíř';

  @override
  String get itemWash => 'Mytí';

  @override
  String get itemPaint => 'Nový lak';

  @override
  String get itemRecruit => 'Najmout parťáka';

  @override
  String msgPaid(String amount) {
    return 'Zaplaceno $amount Kč';
  }

  @override
  String msgNoMoney(String amount) {
    return 'Chybí $amount Kč';
  }

  @override
  String get msgNotHere => 'Tady se to neprodává';

  @override
  String get msgNotNeeded => 'Teď není potřeba';

  @override
  String get msgNeedVehicle => 'Nejdřív sem zajeď';

  @override
  String get msgCannot => 'Na tohle vozidlo ne';

  @override
  String placeOpen(String name) {
    return 'Vstoupit: $name';
  }

  @override
  String get placeNothing => 'Tady zatím nic nekoupíš.';

  @override
  String get placeClose => 'Zavřít';

  @override
  String msgDiedFine(String amount) {
    return 'Probral ses v bistru. Pokuta $amount Kč.';
  }

  @override
  String get jobTaxi => 'Taxi';

  @override
  String get jobDeliver => 'Zásilka';

  @override
  String get jobHit => 'Zásah';

  @override
  String get jobProtect => 'Ochrana';

  @override
  String get jobBomb => 'Nálož';

  @override
  String jobOfferLine(String job, String distance, String reward) {
    return '$job · $distance m · $reward Kč';
  }

  @override
  String get jobTake => 'Vzít';

  @override
  String get jobCancel => 'Zrušit zakázku';

  @override
  String get jobBusy => 'Už jednu zakázku máš.';

  @override
  String get jobsTitle => 'Zakázky';

  @override
  String get objTaxiPick => 'Vyzvedni hosta u značky';

  @override
  String get objTaxiRide => 'Dovez hosta na značku';

  @override
  String get objDeliverGet => 'Vyzvedni balík u značky';

  @override
  String get objDeliverDrop => 'Dovez balík na značku';

  @override
  String get objHit => 'Zastav označený cíl';

  @override
  String get objProtectGo => 'Dojdi ke klientovi';

  @override
  String objProtectGuard(String seconds) {
    return 'Udrž klienta naživu: $seconds s';
  }

  @override
  String get objBombGo => 'U značky podrž Čin a polož nálož';

  @override
  String objBombRun(String seconds) {
    return 'Utíkej! Bouchne za $seconds s';
  }

  @override
  String msgJobTaken(String job) {
    return 'Zakázka: $job';
  }

  @override
  String msgJobDone(String amount) {
    return 'Hotovo. $amount Kč.';
  }

  @override
  String get msgJobFailed => 'Zakázka padla.';

  @override
  String get msgNoSeat => 'Není místo. Vysaď partu.';

  @override
  String get msgFareIn => 'Host nastoupil. Jeď na značku.';

  @override
  String get msgParcelIn => 'Balík je ve voze.';

  @override
  String get msgGuardStart => 'Jdou si pro něj. Drž se u něj.';

  @override
  String get msgBombSet => 'Nálož leží. Utíkej!';

  @override
  String get btnAct => 'Čin';

  @override
  String get newGameButton => 'Nová hra';

  @override
  String get msgRoofUp => 'Jsi na střeše. Čin u schodů tě vrátí dolů.';

  @override
  String get msgRoofDown => 'Zpátky na zemi';

  @override
  String get msgRoofFall => 'Au! Ze střechy to bolí.';

  @override
  String get pauseTitle => 'Pauza';

  @override
  String get infoToggle => 'Info';

  @override
  String get infoHint => 'Názvy míst nad budovami';

  @override
  String get resumeButton => 'Pokračovat';

  @override
  String get quitButton => 'Na úvod (hra je uložená)';

  @override
  String get soundToggle => 'Zvuk';

  @override
  String get vibrationToggle => 'Vibrace';

  @override
  String get crewNames => 'Franta,Jarda,Bohouš,Lojza,Venca,Mirek,Pepa,Tonda,Ruda,Standa';

  @override
  String itemTrain(String name, String level) {
    return 'Výcvik: $name → úroveň $level';
  }

  @override
  String itemArm(String name) {
    return 'Samopal pro: $name';
  }

  @override
  String itemDismiss(String name) {
    return 'Propustit: $name';
  }

  @override
  String itemRejoin(String name, String level) {
    return 'Vzít zpět: $name (úroveň $level)';
  }

  @override
  String itemUpgrade(String weapon, String tier) {
    return 'Vylepšit: $weapon → $tier';
  }

  @override
  String get priceFree => 'zdarma';

  @override
  String reputation(String value) {
    return 'Pověst $value';
  }

  @override
  String msgCrewLevel(String name, String level) {
    return '$name má úroveň $level';
  }

  @override
  String msgCrewBack(String name) {
    return '$name čeká v baru';
  }

  @override
  String get dayNightToggle => 'Den a noc';

  @override
  String get dayNightHint => 'Vypnuto: věčný soumrak.';

  @override
  String clock(String h, String m) {
    return '$h:$m';
  }

  @override
  String get vehTram => 'Tramvaj';

  @override
  String get vehLocomotive => 'Lokomotiva';

  @override
  String get vehCarriage => 'Vagon';

  @override
  String get msgRailWait => 'Počkej, až zastaví';

  @override
  String vehicleHp(int hp) {
    return 'HP $hp';
  }

  @override
  String get weatherToggle => 'Počasí';

  @override
  String get weatherHint => 'Vypnuto: pořád jasno.';

  @override
  String seasonDay(String day, String season) {
    return '$season, $day. den';
  }

  @override
  String get seasonSpring => 'Jaro';

  @override
  String get seasonSummer => 'Léto';

  @override
  String get seasonAutumn => 'Podzim';

  @override
  String get seasonWinter => 'Zima';

  @override
  String get skyClear => 'jasno';

  @override
  String get skyCloudy => 'zataženo';

  @override
  String get skyRain => 'déšť';

  @override
  String get skyStorm => 'bouřka';

  @override
  String get skyFog => 'mlha';

  @override
  String get skySnow => 'sněžení';

  @override
  String get districtDejvice => 'Dejvice';

  @override
  String get districtHanspaulka => 'Hanspaulka';

  @override
  String get districtOrechovka => 'Ořechovka';

  @override
  String get districtSarka => 'Šárka';

  @override
  String get districtLysolaje => 'Lysolaje';

  @override
  String get districtBaba => 'Baba';

  @override
  String get districtPodbaba => 'Podbaba';

  @override
  String get districtPodhori => 'Podhoří';

  @override
  String get districtBubenec => 'Nový Bubeneč';

  @override
  String get districtOldBubenec => 'Starý Bubeneč';

  @override
  String msgDistrictWon(String district) {
    return '$district je tvoje čtvrť';
  }

  @override
  String msgDistrictLost(String district) {
    return 'Čtvrť $district ti vyklouzla';
  }

  @override
  String msgTribute(String amount) {
    return 'Tvoje čtvrti platí $amount Kč';
  }

  @override
  String get districtsToggle => 'Čtvrti';

  @override
  String districtInfluence(String district, String percent) {
    return '$district · vliv $percent %';
  }

  @override
  String get districtOwned => 'tvoje';

  @override
  String get roleBase => 'Základna';

  @override
  String get siteBase0 => 'Garáže U Lípy';

  @override
  String get siteBase1 => 'Stará sodovkárna';

  @override
  String get siteBase2 => 'Dílny Na Výsluní';

  @override
  String get siteBase3 => 'Dvůr U Kaštanu';

  @override
  String get itemBuyBase => 'Koupit jako základnu';

  @override
  String get itemStash => 'Uložit náboje do skladu';

  @override
  String itemUnstash(String count) {
    return 'Vzít náboje ze skladu ($count)';
  }

  @override
  String get itemPark => 'Zaparkovat v garáži';

  @override
  String itemFetch(String vehicle) {
    return 'Vyjet: $vehicle';
  }

  @override
  String get itemBuildTurret => 'Kulometné hnízdo na střeše';

  @override
  String get itemBuildMedic => 'Lékárna u dveří';

  @override
  String get itemBuildGarage => 'Třetí stání v garáži';

  @override
  String itemGuard(String name) {
    return '$name: hlídat základnu';
  }

  @override
  String itemRecall(String name) {
    return '$name: zpět do party';
  }

  @override
  String get baseOther => 'Tvoje základna je jinde.';

  @override
  String baseInfo(String used, String stalls, String ammo) {
    return 'Garáž $used/$stalls · sklad $ammo nábojů';
  }

  @override
  String get msgDone => 'Hotovo';

  @override
  String get gangName => 'Fialová ruka';

  @override
  String msgRaidOnBase(String gang) {
    return '$gang jde na tvoji základnu! Máš minutu.';
  }

  @override
  String msgRaidOnDistrict(String gang, String district) {
    return '$gang jde na čtvrť $district! Máš minutu.';
  }

  @override
  String get msgRaidStart => 'Nájezd začal!';

  @override
  String msgRaidRepelled(String amount) {
    return 'Nájezd odražen. $amount Kč.';
  }

  @override
  String get msgRaidLostBase => 'Gang vyplenil sklad základny.';

  @override
  String msgRaidLostDistrict(String district) {
    return 'Gang ti vzal vliv ve čtvrti $district.';
  }

  @override
  String msgGangBeaten(String gang, String amount) {
    return 'Sídlo gangu $gang padlo! $amount Kč.';
  }

  @override
  String get itemBuildWall => 'Hradba a brána';

  @override
  String mapGangSeat(String gang) {
    return 'Sídlo: $gang';
  }

  @override
  String get jobClear => 'Vyhnat gang';

  @override
  String get objClear => 'Vyžeň gang z označeného rohu';

  @override
  String debugPad(String state) {
    return 'Ovladač: $state';
  }

  @override
  String get btnHandbrake => 'Ruční';

  @override
  String get padConnected => 'Ovladač připojen · ≡ pauza · ⋯ mapa';

  @override
  String get padDisconnected => 'Ovladač odpojen, hra stojí';

  @override
  String get padTitle => 'Ovladač';

  @override
  String get padHint => 'S připojeným ovladačem (Backbone, Xbox, DualSense).';

  @override
  String get padInvertAim => 'Obrátit osu Y míření';

  @override
  String get padColControl => 'Prvek';

  @override
  String get padColFoot => 'Pěšky';

  @override
  String get padColCar => 'V autě';

  @override
  String get padLeftStick => 'Levá páčka';

  @override
  String get padRightStick => 'Pravá páčka';

  @override
  String get padDpad => 'Kříž';

  @override
  String get padWalk => 'chůze';

  @override
  String get padSteer => 'řízení, ↓ ruční brzda';

  @override
  String get padAim => 'míření (přichytí se k nepříteli)';

  @override
  String get padLook => 'rozhlédnutí';

  @override
  String get padThrottle => 'plyn';

  @override
  String get padBrake => 'brzda, couvání';

  @override
  String get padPrevNext => '← → zbraň, ↑ mapa, ↓ Info';

  @override
  String get padMapInfo => '↑ mapa, ↓ Info';

  @override
  String get padNextWeapon => 'další zbraň';

  @override
  String get padCarGun => 'Pal (kulomet)';

  @override
  String get padCrew => 'vysadit / povolat partu';

  @override
  String get padPause => 'pauza';

  @override
  String get padNone => '–';

  @override
  String get padRotate => 'S ovladačem otočit na šířku';

  @override
  String padState(String state) {
    return 'Stav: $state';
  }

  @override
  String get padNoneConnected => 'žádný ovladač';

  @override
  String get kbTitle => 'Klávesnice a myš';

  @override
  String get kbDrive => 'plyn, brzda, řízení';

  @override
  String get kbMouse => 'Myš';

  @override
  String get kbLeftButton => 'Levé tlačítko';

  @override
  String get kbWheel => 'Kolečko, Q / C';

  @override
  String get kbSpace => 'Mezerník';

  @override
  String get kbInfo => 'jména míst';

  @override
  String get fullscreenToggle => 'Celá obrazovka';

  @override
  String get fullscreenHint => 'F11 nebo Alt+Enter';
}
