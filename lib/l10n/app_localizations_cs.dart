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
  String get aboutBody =>
      'Mapová data © přispěvatelé OpenStreetMap, k dispozici pod licencí Open Database License. Hlas Kasandra © Ondřej Šimek, CC BY 4.0. Zvuky a hudba vznikly pro tuto hru.';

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
  String get zoomLabel => 'Záběr kamery';

  @override
  String get zoomHint =>
      'Kolik města vidíš kolem sebe. Za hry: Ctrl + kolečko, Page Up / Page Down, dva prsty na displeji nebo R3 na ovladači.';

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
  String get btnJump => 'Úskok';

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
  String get weaponFists => 'Pěsti';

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
  String get msgTakedown => 'Potichu složen.';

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
  String get figureLabTitle => 'Dílna figurek';

  @override
  String get figureLabHint => 'Všechny pohyby figurky, zpomalení, vzhled a zbraň (ladění)';

  @override
  String get figureLabSlow => 'Zpomalit';

  @override
  String get figureLabLook => 'Jiný vzhled';

  @override
  String get figureLabWeapon => 'Zbraň';

  @override
  String get padSprint => 'sprint';

  @override
  String get padLock => 'zamknout soupeře';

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
  String get kbWheel => 'Kolečko, Q / C, 1–6';

  @override
  String get kbZoomKeys => 'Ctrl + kolečko, Page Up / Down, + / −';

  @override
  String get padZoom => 'záběr kamery';

  @override
  String get kbSpace => 'Mezerník';

  @override
  String get kbInfo => 'jména míst';

  @override
  String get fullscreenToggle => 'Celá obrazovka';

  @override
  String get fullscreenHint => 'F11 nebo Alt+Enter';

  @override
  String get quipCarjack1 => 'Půjčím si to. Vrátím. Možná.';

  @override
  String get quipCarjack2 => 'Klid, jen zkušební jízda.';

  @override
  String get quipCarjack3 => 'Hezký auto. Teď moje.';

  @override
  String get quipNoAmmo1 => 'Cvak. To není dobrý zvuk.';

  @override
  String get quipNoAmmo2 => 'Náboje došly, sebevědomí zůstává.';

  @override
  String get quipNoAmmo3 => 'Prázdno. Jako lednice v pondělí.';

  @override
  String get quipDied1 => 'Tohle se nepočítá.';

  @override
  String get quipDied2 => 'Au. Ale stylově.';

  @override
  String get quipDied3 => 'Příště to zkusím bez umírání.';

  @override
  String get quipJobDone1 => 'Hotovo. Ani zapotit se nebylo potřeba.';

  @override
  String get quipJobDone2 => 'Další spokojenej zákazník.';

  @override
  String get quipJobDone3 => 'Profesionál. Skoro.';

  @override
  String get quipJobFailed1 => 'To byl jen trénink.';

  @override
  String get quipJobFailed2 => 'No… aspoň že nikdo nekouká.';

  @override
  String get quipJobFailed3 => 'Hm. Tak tohle nevyšlo.';

  @override
  String get quipRain1 => 'Super. Zase prší.';

  @override
  String get quipRain2 => 'Hanspaulka v dešti. Romantika.';

  @override
  String get quipRain3 => 'Kdo objednal vodu?';

  @override
  String get quipSplash1 => 'Vltava je studenější, než vypadá.';

  @override
  String get quipSplash2 => 'Plavky jsou doma, samozřejmě.';

  @override
  String get quipDistrictWon1 => 'Tahle čtvrť je teď naše.';

  @override
  String get quipDistrictWon2 => 'Nová adresa, stejnej šéf.';

  @override
  String get quipDistrictLost1 => 'To si vezmeme zpátky.';

  @override
  String get quipDistrictLost2 => 'Tohle bolí víc než kulka.';

  @override
  String get quipRaid1 => 'Návštěva. Bez ohlášení. Jak milé.';

  @override
  String get quipRaid2 => 'Někdo jde na naši základnu. Odvážný.';

  @override
  String get quipCrash1 => 'Ten sloup tam předtím nebyl.';

  @override
  String get quipCrash2 => 'Pojišťovna bude nadšená.';

  @override
  String get quipCrash3 => 'Parkovací senzory by se hodily.';

  @override
  String get quipPaid1 => 'Peníze jsou jen papír.';

  @override
  String get quipPaid2 => 'Za tohle by doma vynadali.';

  @override
  String get quipPaid3 => 'Nákupní terapie.';

  @override
  String get quipTram1 => 'Tramvaj má vždycky přednost. Bohužel.';

  @override
  String get quipTram2 => 'Tramvaj zvoní. Uhýbám.';

  @override
  String get quipIdle1 => 'Tak co, budeme tu jen stát?';

  @override
  String get quipIdle2 => 'Hanspaulka se sama nevyloupí.';

  @override
  String get quipIdle3 => 'Nuda. Krásná, klidná nuda.';

  @override
  String get radioHost11 => 'Posloucháte Hanspaulka FM. Funk, který vám nikdo neukradne.';

  @override
  String get radioHost12 => 'Hanspaulka FM. Hrajeme, i když nikdo neposlouchá.';

  @override
  String get radioHost21 => 'Podbaba Rock. Nahlas, protože sousedi stejně nespí.';

  @override
  String get radioHost22 => 'Tady Podbaba Rock. Kytary, beton a Vltava.';

  @override
  String get radioHost31 => 'Baba Lounge. Jazz pro pomalé jízdy.';

  @override
  String get radioHost32 => 'Baba Lounge. Zpomalte. Nebo aspoň dělejte, že jo.';

  @override
  String get radioStation1 => 'Hanspaulka FM';

  @override
  String get radioStation2 => 'Podbaba Rock';

  @override
  String get radioStation3 => 'Baba Lounge';

  @override
  String get radioOff => 'Rádio vypnuto';

  @override
  String get btnHorn => 'Troubit';

  @override
  String get btnRadio => 'Rádio';

  @override
  String get soundEffectsVolume => 'Efekty';

  @override
  String get soundVoiceVolume => 'Hlasy';

  @override
  String get soundMusicVolume => 'Hudba a rádio';

  @override
  String get subtitlesToggle => 'Titulky hlášek';

  @override
  String get subtitlesHint => 'Co postava říká, se ukáže i jako text.';

  @override
  String get msgLowFuel => 'Dochází benzín, šipka ukazuje k pumpě';

  @override
  String get msgJerrycan => 'Dolito z kanystru';

  @override
  String get itemJerrycan => 'Kanystr s benzínem';

  @override
  String get speedUnit => 'km/h';

  @override
  String get weaponBarHint => 'Ťukni na zbraň, nebo zmáčkni 1–6 (1 = pěsti)';

  @override
  String get tipsTitle => 'Tipy';

  @override
  String get tipOffroad => 'Mimo silnici a chodník auto jede pomaleji a špiní se.';

  @override
  String get tipJerrycan => 'Kanystr z pumpy se dolije sám, když nasedneš do auta s méně než polovinou nádrže.';

  @override
  String get tipSpeed => 'Tachometr zčervená nad povolenou rychlostí ulice.';

  @override
  String get vehPolice => 'Policejní auto';

  @override
  String get rolePolice => 'Služebna';

  @override
  String get sitePolice0 => 'Služebna Dejvice';

  @override
  String get sitePolice1 => 'Městská policie';

  @override
  String get sitePolice2 => 'Okrsek Hanspaulka';

  @override
  String get sitePolice3 => 'Okrsek Podbaba';

  @override
  String get itemNewPlates => 'Nová poznávací značka';

  @override
  String get itemPayFine => 'Zaplatit pokutu';

  @override
  String get jobAmends => 'Smír';

  @override
  String get objAmendsGet => 'Vyzvedni dárek pro čtvrť';

  @override
  String get objAmendsDrop => 'Doruč dárek, ať ti čtvrť odpustí';

  @override
  String msgWantedUp(String level) {
    return 'Hledanost $level';
  }

  @override
  String msgWantedDown(String level) {
    return 'Policie tě ztrácí z očí, hledanost $level';
  }

  @override
  String get msgWantedGone => 'Policie tě ztratila';

  @override
  String get msgArrested => 'Dopaden!';

  @override
  String msgSurrendered(String amount) {
    return 'Pokuta $amount Kč zaplacena';
  }

  @override
  String msgBribed(String amount) {
    return 'Úplatek $amount Kč vzali, jsi čistý';
  }

  @override
  String get msgBribeFailed => 'Úplatek nevzali! Hledanost stoupá';

  @override
  String get msgFled => 'Utíkáš! Hledanost stoupá';

  @override
  String msgSpeedFine(String amount) {
    return 'Pokuta za rychlost $amount Kč';
  }

  @override
  String msgCompensation(String amount) {
    return 'Odškodné rodině $amount Kč';
  }

  @override
  String msgDistrictHated(String district) {
    return '$district tě nenávidí';
  }

  @override
  String get msgMegaphoneCar => 'Policie! Zastavte vozidlo!';

  @override
  String get msgMegaphoneFoot => 'Policie! Stůj, ruce vzhůru!';

  @override
  String get msgWantedCleared => 'Policie po tobě nepátrá';

  @override
  String wantedLabel(String level) {
    return 'Hledanost $level z 5';
  }

  @override
  String get arrestTitle => 'Dopaden';

  @override
  String arrestBody(String level) {
    return 'Policie tě má. Hledanost $level.';
  }

  @override
  String arrestSurrender(String amount) {
    return 'Vzdát se: pokuta $amount Kč';
  }

  @override
  String arrestSurrenderAmmo(String amount) {
    return 'Vzdát se: pokuta $amount Kč, zabaví náboje';
  }

  @override
  String arrestBribe(String amount) {
    return 'Uplatit: $amount Kč';
  }

  @override
  String arrestBribeShort(String amount) {
    return 'Na úplatek $amount Kč nemáš';
  }

  @override
  String get arrestFlee => 'Utéct';

  @override
  String get arrestHint => 'Úplatek nemusí vyjít, útěk hledanost zvedne.';

  @override
  String get posterWanted => 'HLEDÁ SE';

  @override
  String get tipPolice =>
      'Policie se dozví jen to, co někdo viděl nebo slyšel. Mimo její dohled hledanost klesá; dílna ji smaže přestříkáním nebo novou značkou.';

  @override
  String get tipHated => 'Čtvrť, kde zabíjíš lidi, tě začne nenávidět. Smířit se dá jen zakázkou Smír z dispečinku.';

  @override
  String get tipMelee =>
      'Pěsti jsou v prvním slotu: levá, pravá, kop. Se zbraní v ruce udeříš zblízka pažbou. Rána zezadu do někoho, kdo o tobě neví, ho složí potichu.';

  @override
  String get tipRoll =>
      'Úskok je kotoul: na chvíli tě nic nezasáhne. U plotu nebo u lodi tlačítko skočí. Sprint: stick až na okraj, Ctrl, na ovladači L3; L2 zamkne soupeře.';

  @override
  String get wardrobeTitle => 'Šatna';

  @override
  String get wardrobeTabLook => 'Postava';

  @override
  String get wardrobeTabGang => 'Gang';

  @override
  String get wardrobeTabCrew => 'Parta';

  @override
  String get wardrobeStart => 'Do ulic';

  @override
  String get wardrobeDone => 'Hotovo';

  @override
  String get wardrobeShuffle => 'Náhodně';

  @override
  String get wardrobeGangName => 'Jméno gangu';

  @override
  String get wardrobeGangDefault => 'Hanspaulští';

  @override
  String get wardrobeColourA => 'Hlavní barva';

  @override
  String get wardrobeColourB => 'Druhá barva';

  @override
  String get wardrobeEmblem => 'Znak';

  @override
  String get wardrobeCrewEmpty => 'Zatím nemáš partu. Najmi ji v baru.';

  @override
  String get wardrobeCrewHint => 'Parta nosí barvy gangu.';

  @override
  String get itemWardrobe => 'Šatna';

  @override
  String get itemDressCrew => 'Převléct partu';

  @override
  String get lookGender => 'Pohlaví';

  @override
  String get lookGenderOptions => 'Muž,Žena,Androgynní';

  @override
  String get lookEthnicity => 'Původ';

  @override
  String get lookEthnicityOptions =>
      'Středomořský,Severský,Latinskoamerický,Blízkovýchodní,Jihoasijský,Východoasijský,Jihovýchodoasijský,Africký';

  @override
  String get lookBuild => 'Stavba těla';

  @override
  String get lookBuildOptions => 'Běžná,Štíhlá,Atletická,Svalnatá,Plnoštíhlá';

  @override
  String get lookHeight => 'Výška';

  @override
  String get lookHeightOptions => 'Běžná,Drobná,Vysoká';

  @override
  String get lookHairStyle => 'Účes';

  @override
  String get lookHairStyleOptions =>
      'Krátké,Ježek,Holá hlava,Undercut,Čírka,Mikádo,Dlouhé rovné,Kudrnaté,Afro,Dready,Culík,Drdol';

  @override
  String get lookHairColor => 'Barva vlasů';

  @override
  String get lookHairColorOptions => 'Tmavě hnědá,Černá,Hnědá,Blond,Platinová,Zrzavá,Šedá,Bílá,Modrá,Růžová,Zelená';

  @override
  String get lookBeard => 'Vousy';

  @override
  String get lookBeardOptions => 'Oholený,Strniště,Krátké,Plnovous,Bradka,Knír';

  @override
  String get lookOutfit => 'Oblečení';

  @override
  String get lookOutfitOptions => 'Streetwear,Ležérní,Košile a džíny,Tílko,Kůže,Oblek,Svetr,Sportovní,Punk,Gangsta';

  @override
  String get lookOutfitColor => 'Barva oblečení';

  @override
  String get lookOutfitColorOptions => 'Šedá,Černá,Bílá,Červená,Modrá,Zelená,Růžová,Fialová,Zlatá,Béžová';

  @override
  String get lookHeadwear => 'Pokrývka hlavy';

  @override
  String get lookHeadwearOptions => 'Žádná,Kšiltovka,Čepice,Klobouk,Baret,Šátek';

  @override
  String get lookGlasses => 'Brýle';

  @override
  String get lookGlassesOptions => 'Žádné,Dioptrické,Kulaté,Sluneční';

  @override
  String get btnReload => 'Přebít';

  @override
  String itemMagazine(String weapon, String tier) {
    return 'Větší zásobník: $weapon → $tier';
  }

  @override
  String itemFastReload(String weapon, String tier) {
    return 'Rychlejší přebíjení: $weapon → $tier';
  }

  @override
  String get hudReloading => 'přebíjím';

  @override
  String get tipReload =>
      'Zásobník se po vystřílení přebije sám. Přebít dřív: R, na ovladači X, nebo klepni na zbraň v liště.';

  @override
  String get vehRattler => 'Rachotina';

  @override
  String get vehSports => 'Sporťák';

  @override
  String get msgStall => 'Motor chcípl';

  @override
  String get shoutSpot1 => 'Hej, ty!';

  @override
  String get shoutSpot2 => 'Tamhle je!';

  @override
  String get shoutSpot3 => 'Co tu čumíš?';

  @override
  String get shoutSpotAngry1 => 'Teď tě dostanem!';

  @override
  String get shoutSpotAngry2 => 'Už neutečeš!';

  @override
  String get shoutSpotAngry3 => 'Tak zas ty, jo?';

  @override
  String get shoutFire1 => 'Pal!';

  @override
  String get shoutFire2 => 'Střílej!';

  @override
  String get shoutFire3 => 'Kryjte mě!';

  @override
  String get shoutFireAngry1 => 'Výpal!';

  @override
  String get shoutFireAngry2 => 'Rozstřílejte to!';

  @override
  String get shoutFireAngry3 => 'Žádný slitování!';

  @override
  String get shoutFlee1 => 'Padáme!';

  @override
  String get shoutFlee2 => 'Mizíme odsud!';

  @override
  String get shoutFlee3 => 'Tohle nestojí za to!';

  @override
  String get wardrobeFace => 'Tvář';

  @override
  String get wardrobeImport => 'Nahrát z Avataru';

  @override
  String get wardrobeImportBad => 'Tohle není balíček postavy z Avataru (.rajon).';

  @override
  String wardrobeImported(String name) {
    return '$name je v šatně.';
  }

  @override
  String get wardrobeOwnFace => 'Vlastní';

  @override
  String get wardrobeNoFace => 'Bez tváře';

  @override
  String get msgPlayerJoined => 'Hráč 2 je ve hře.';

  @override
  String get msgPlayerLeft => 'Hráč 2 odešel.';

  @override
  String get msgRegrouped => 'Hráč 2 se moc vzdálil, je zpátky u tebe.';

  @override
  String get msgPassenger => 'Jedete spolu, spolujezdec může střílet.';

  @override
  String hudPlayer(String n) {
    return 'Hráč $n';
  }

  @override
  String get pauseJoin => 'Přidat hráče 2';

  @override
  String get pauseJoinHint => 'Hraje na ovladači; druhý ovladač se připojí i tlačítkem ≡.';

  @override
  String get pauseLeave => 'Odpojit hráče 2';

  @override
  String get joinNoPad => 'Pro hráče 2 připoj ovladač.';

  @override
  String get netTitle => 'Hrát po síti';

  @override
  String get netIntro =>
      '2–8 hráčů v jedné Hanspaulce, každý na svém zařízení. Jeden založí místnost, ostatní zadají její kód.';

  @override
  String get netName => 'Tvoje jméno';

  @override
  String get netCreate => 'Založit místnost';

  @override
  String get netCode => 'Kód místnosti';

  @override
  String get netJoin => 'Připojit';

  @override
  String get netCopy => 'Zkopírovat kód';

  @override
  String get netShare => 'Pošli kód kamarádům.';

  @override
  String get netHost => 'Zakladatel';

  @override
  String get netYou => 'ty';

  @override
  String get netStart => 'Spustit hru';

  @override
  String get netNeedMore => 'Čeká se na dalšího hráče';

  @override
  String get netWaitHost => 'Čeká se, až zakladatel spustí hru.';

  @override
  String get netLeave => 'Odejít ze hry';

  @override
  String get netConnecting => 'Připojuji…';

  @override
  String get netOffline => 'Server není dostupný. Zkontroluj připojení.';

  @override
  String get netVersion => 'Ostatní mají jinou verzi hry. Aktualizujte ji všude.';

  @override
  String get netNotFound => 'Taková místnost není. Zkontroluj kód.';

  @override
  String get netFull => 'Místnost je plná.';

  @override
  String get netRunning => 'Hra už začala.';

  @override
  String get netBusy => 'Server je plný, zkus to později.';

  @override
  String get netLost => 'Spojení se ztratilo.';

  @override
  String get netCreateLan => 'Založit přes Wi-Fi bez internetu';

  @override
  String get netLanHint =>
      'Bez internetu stačí stejná Wi-Fi nebo hotspot jednoho z vás. Zakladatel nesmí z appky odejít, hra běží přes jeho zařízení.';

  @override
  String get netShareLan => 'Řekni kód hráčům na stejné Wi-Fi. Appku nech otevřenou.';

  @override
  String netOtherCodes(String codes) {
    return 'Nejde se připojit? Zkuste: $codes';
  }

  @override
  String get netNoWifi => 'Tohle zařízení není na Wi-Fi. Připoj ho, nebo zapni hotspot.';

  @override
  String get netLanOffline =>
      'Zařízení zakladatele neodpovídá. Musíte být na stejné Wi-Fi a appka musí mít povolenou místní síť.';

  @override
  String get netOverTitle => 'Hra skončila';

  @override
  String get netDrifted => 'Hra už neběží všem stejně. Radši začněte znovu.';

  @override
  String netPlayerLeft(String name) {
    return '$name: odchod ze hry';
  }

  @override
  String netWaitingFor(String name) {
    return 'Čeká se na: $name';
  }

  @override
  String get statsToggle => 'Anonymní statistiky';

  @override
  String get statsHint => 'Počty toho, co se používá, bez identifikátoru a osobních údajů.';

  @override
  String get rateApp => 'Ohodnotit hru';

  @override
  String get contactAuthor => 'Napsat autorovi';

  @override
  String get modeFree => 'Volná jízda';

  @override
  String get modeFreeHint => 'Celé město, společné zakázky i policie.';

  @override
  String get modeSpy => 'Na špiona';

  @override
  String get spyDistrict => 'Čtvrť';

  @override
  String get spyRules =>
      'Vypadáš jako náhodný chodec a ostatní hráči taky. Najdi je a potichu je slož zezadu (2 body, jinak 1). Splynout: jdeš po chodníku jako ostatní. Za chodce ztratíš bod a 10 s tě všichni vidí.';

  @override
  String get btnBlend => 'Splynout';

  @override
  String get spyHidden => 'splýváš s davem';

  @override
  String get spyOpen => 'nápadný pohyb';

  @override
  String spySeen(String seconds) {
    return 'všichni tě vidí: $seconds s';
  }

  @override
  String get spyOutside => 'vrať se do oblasti';

  @override
  String get spyOver => 'Konec kola';

  @override
  String spyNext(String seconds) {
    return 'Konec kola · další za $seconds s';
  }

  @override
  String spyWins(String count) {
    return 'vyhraná kola: $count';
  }

  @override
  String msgSpyRound(String round) {
    return 'Kolo $round: hledej ostatní hráče';
  }

  @override
  String msgSpyKill(String killer, String victim, String points) {
    return '$killer → $victim (+$points)';
  }

  @override
  String msgSpyOut(String victim) {
    return '$victim: vyřazení bez bodu';
  }

  @override
  String msgSpyWrong(String name) {
    return '$name: to byl jen chodec';
  }

  @override
  String get msgSpyBlend => 'Splýváš s davem';

  @override
  String get msgSpyNoWalk => 'Poblízku není chodník';
}
