// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get appTitle => 'Rajón';

  @override
  String get titleKicker => 'HANSPAULKA';

  @override
  String get titleTagline => 'Step out of the car, take the jobs and gather a crew. The neighbourhood remembers.';

  @override
  String get playButton => 'Play';

  @override
  String get aboutButton => 'About';

  @override
  String get aboutTitle => 'About Rajón';

  @override
  String get aboutBody =>
      'Map data © OpenStreetMap contributors, available under the Open Database License. Kasandra voice © Ondřej Šimek, CC BY 4.0. Sounds and music were made for this game.';

  @override
  String get closeButton => 'Close';

  @override
  String get backButton => 'Back';

  @override
  String debugOverlay(String fps, String stepMs, String drawMs) {
    return '$fps fps · step $stepMs ms · draw $drawMs ms';
  }

  @override
  String get loadingMap => 'Loading the map…';

  @override
  String get mapTitle => 'Map';

  @override
  String get mapButton => 'Map';

  @override
  String get osmAttribution => '© OpenStreetMap contributors';

  @override
  String get debugFly => 'Fly';

  @override
  String debugMap(int tiles, int buildings) {
    return '$tiles tiles · $buildings buildings';
  }

  @override
  String get settingsButton => 'Settings';

  @override
  String get settingsTitle => 'Settings';

  @override
  String get schemeLabel => 'Controls';

  @override
  String get schemeA => 'A: stick and buttons';

  @override
  String get schemeB => 'B: two sticks';

  @override
  String get schemeHint => 'Look around: drag across the map. On a keyboard, Shift and a direction.';

  @override
  String get zoomLabel => 'Camera view';

  @override
  String get zoomHint =>
      'How much of the city you see around you. During play: Ctrl + wheel, Page Up / Page Down, two fingers on the screen or R3 on a controller.';

  @override
  String get heightLabel => 'Building height';

  @override
  String heightValue(int percent) {
    return '$percent %';
  }

  @override
  String get heightHint => 'How tall the tallest buildings are drawn. Lower shows more of the street.';

  @override
  String get btnVehicle => 'Car';

  @override
  String get btnJump => 'Roll';

  @override
  String get btnDeck => 'Deck';

  @override
  String get ammoNone => '–';

  @override
  String money(String amount) {
    return 'CZK $amount';
  }

  @override
  String vehicleStatus(int hp, int fuel) {
    return 'HP $hp · fuel $fuel %';
  }

  @override
  String get vehCompact => 'Key';

  @override
  String get vehSedan => 'Distance';

  @override
  String get vehTaxi => 'Relay';

  @override
  String get vehVan => 'Crate';

  @override
  String get vehBus => 'Galleon';

  @override
  String get vehTruck => 'Flatbed';

  @override
  String get vehLorry => 'Hauler';

  @override
  String get vehTankSmall => 'Ant';

  @override
  String get vehTankLarge => 'Steel';

  @override
  String get vehBoat => 'Barge';

  @override
  String get vehFerry => 'Ferry';

  @override
  String msgBoarded(String name) {
    return 'You got in: $name';
  }

  @override
  String get msgLeft => 'You got out';

  @override
  String get msgNoVehicle => 'No vehicle nearby';

  @override
  String get msgDockFirst => 'Pull up to the shore';

  @override
  String get msgSplash => 'Not into the water';

  @override
  String get msgEmptyTank => 'Empty tank';

  @override
  String get msgOnDeck => 'You are on deck';

  @override
  String get msgAtHelm => 'You are at the helm';

  @override
  String get msgCarjacked => 'The driver ran off. The car is yours.';

  @override
  String get weaponFists => 'Fists';

  @override
  String get weaponPistol => 'Pistol';

  @override
  String get weaponSmg => 'SMG';

  @override
  String get weaponGrenade => 'Grenades';

  @override
  String get weaponRocket => 'Rocket launcher';

  @override
  String get weaponFlamer => 'Flamethrower';

  @override
  String get weaponMg => 'Machine gun';

  @override
  String get weaponCannon => 'Cannon';

  @override
  String get weaponVest => 'Vest';

  @override
  String get btnFire => 'Fire';

  @override
  String get btnWeapon => 'Weapon';

  @override
  String get btnMine => 'Mine';

  @override
  String get btnDrop => 'Drop off';

  @override
  String msgNoAmmo(String weapon) {
    return 'No ammo: $weapon';
  }

  @override
  String get msgBurning => 'It is burning! Get out and stand back';

  @override
  String get msgCrewDown => 'A crew member is down';

  @override
  String get msgDied => 'You were knocked out. Back at the start.';

  @override
  String get msgMineLimit => 'Five mines are already down';

  @override
  String msgPickedUp(String weapon) {
    return 'Picked up: $weapon';
  }

  @override
  String get debugArmor => 'Plating';

  @override
  String get debugRepair => 'Repair';

  @override
  String get debugCrew => '+ crew';

  @override
  String get roleDispatch => 'Dispatch';

  @override
  String get siteDispatch0 => 'Antenna Dispatch';

  @override
  String get siteDispatch1 => 'Noticeboard Dispatch';

  @override
  String get siteDispatch2 => 'Lookout Dispatch';

  @override
  String get roleFuel => 'Fuel';

  @override
  String get siteFuel0 => 'Pump Corner Fuel';

  @override
  String get siteFuel1 => 'Jerrycan Fuel';

  @override
  String get siteFuel2 => 'Express Fuel';

  @override
  String get siteFuel3 => 'Hilltop Fuel';

  @override
  String get roleWorkshop => 'Workshop';

  @override
  String get siteWorkshop0 => 'Jack Workshop';

  @override
  String get siteWorkshop1 => 'Spanner Workshop';

  @override
  String get siteWorkshop2 => 'Sheet Metal Workshop';

  @override
  String get siteWorkshop3 => 'Gate Workshop';

  @override
  String get roleBistro => 'Bistro';

  @override
  String get siteBistro0 => 'Schnitzel Bistro';

  @override
  String get siteBistro1 => 'Pocket Bistro';

  @override
  String get siteBistro2 => 'Corner Bistro';

  @override
  String get siteBistro3 => 'Casserole Bistro';

  @override
  String get siteBistro4 => 'Below Baba Bistro';

  @override
  String get siteBistro5 => 'Sausage Bistro';

  @override
  String get roleBar => 'Crew bar';

  @override
  String get siteBar0 => 'Crew Bar Anchor';

  @override
  String get siteBar1 => 'Crew Bar Neon';

  @override
  String get siteBar2 => 'Crew Bar Barrel';

  @override
  String get siteBar3 => 'Crew Bar Boatman';

  @override
  String get roleArmory => 'Armoury';

  @override
  String get siteArmory0 => 'Grille Armoury';

  @override
  String get siteArmory1 => 'Shopfront Armoury';

  @override
  String get siteArmory2 => 'Safety Catch Armoury';

  @override
  String get roleHarbour => 'Harbour';

  @override
  String get siteHarbour0 => 'Current Harbour';

  @override
  String get siteHarbour1 => 'Footbridge Harbour';

  @override
  String get siteHarbour2 => 'Ripple Harbour';

  @override
  String get siteHarbour3 => 'Mooring Harbour';

  @override
  String get mapLegend => 'Legend';

  @override
  String get itemFood => 'Hot meal (+40 health)';

  @override
  String get itemVest => 'Vest';

  @override
  String itemAmmo(String weapon) {
    return 'Ammo: $weapon';
  }

  @override
  String get itemRefuel => 'Fill the tank';

  @override
  String get itemRepair => 'Repair';

  @override
  String get itemPlate => 'Armour plating';

  @override
  String get itemWash => 'Wash';

  @override
  String get itemPaint => 'Repaint';

  @override
  String get itemRecruit => 'Hire a crew member';

  @override
  String msgPaid(String amount) {
    return 'Paid $amount CZK';
  }

  @override
  String msgNoMoney(String amount) {
    return '$amount CZK short';
  }

  @override
  String get msgNotHere => 'Not sold here';

  @override
  String get msgNotNeeded => 'Not needed now';

  @override
  String get msgNeedVehicle => 'Drive in first';

  @override
  String get msgCannot => 'Not for this vehicle';

  @override
  String placeOpen(String name) {
    return 'Enter: $name';
  }

  @override
  String get placeNothing => 'Nothing to buy here yet.';

  @override
  String get placeClose => 'Close';

  @override
  String msgDiedFine(String amount) {
    return 'You came round at the bistro. Fine $amount CZK.';
  }

  @override
  String get jobTaxi => 'Taxi';

  @override
  String get jobDeliver => 'Parcel';

  @override
  String get jobHit => 'Hit';

  @override
  String get jobProtect => 'Bodyguard';

  @override
  String get jobBomb => 'Charge';

  @override
  String jobOfferLine(String job, String distance, String reward) {
    return '$job · $distance m · $reward CZK';
  }

  @override
  String get jobTake => 'Take';

  @override
  String get jobCancel => 'Drop the job';

  @override
  String get jobBusy => 'You already have a job.';

  @override
  String get jobsTitle => 'Jobs';

  @override
  String get objTaxiPick => 'Pick up the fare at the marker';

  @override
  String get objTaxiRide => 'Drive the fare to the marker';

  @override
  String get objDeliverGet => 'Collect the parcel at the marker';

  @override
  String get objDeliverDrop => 'Deliver the parcel to the marker';

  @override
  String get objHit => 'Take down the marked target';

  @override
  String get objProtectGo => 'Get to the client';

  @override
  String objProtectGuard(String seconds) {
    return 'Keep the client alive: $seconds s';
  }

  @override
  String get objBombGo => 'Hold Act at the marker to plant the charge';

  @override
  String objBombRun(String seconds) {
    return 'Run! It blows in $seconds s';
  }

  @override
  String msgJobTaken(String job) {
    return 'Job taken: $job';
  }

  @override
  String msgJobDone(String amount) {
    return 'Job done. $amount CZK.';
  }

  @override
  String get msgJobFailed => 'The job is off.';

  @override
  String get msgNoSeat => 'No free seat. Drop the crew off.';

  @override
  String get msgFareIn => 'The fare is in. Drive to the marker.';

  @override
  String get msgParcelIn => 'Parcel on board.';

  @override
  String get msgGuardStart => 'They are coming. Stay close.';

  @override
  String get msgBombSet => 'Charge set. Run!';

  @override
  String get btnAct => 'Act';

  @override
  String get newGameButton => 'New game';

  @override
  String get msgRoofUp => 'On the roof. Act at the stairs takes you down.';

  @override
  String get msgRoofDown => 'Back on the ground';

  @override
  String get msgRoofFall => 'Ouch! That was a long way down.';

  @override
  String get msgTakedown => 'Taken down quietly.';

  @override
  String get pauseTitle => 'Pause';

  @override
  String get infoToggle => 'Info';

  @override
  String get infoHint => 'Place names over the buildings';

  @override
  String get resumeButton => 'Carry on';

  @override
  String get quitButton => 'To the title (the game is saved)';

  @override
  String get soundToggle => 'Sound';

  @override
  String get vibrationToggle => 'Vibration';

  @override
  String itemTrain(String name, String level) {
    return 'Training: $name → level $level';
  }

  @override
  String itemArm(String name) {
    return 'SMG for $name';
  }

  @override
  String itemDismiss(String name) {
    return 'Let $name go';
  }

  @override
  String itemRejoin(String name, String level) {
    return 'Take $name back (level $level)';
  }

  @override
  String itemUpgrade(String weapon, String tier) {
    return 'Upgrade: $weapon → $tier';
  }

  @override
  String get priceFree => 'free';

  @override
  String reputation(String value) {
    return 'Reputation $value';
  }

  @override
  String msgCrewLevel(String name, String level) {
    return '$name reached level $level';
  }

  @override
  String msgCrewBack(String name) {
    return '$name is waiting at the bar';
  }

  @override
  String get dayNightToggle => 'Day and night';

  @override
  String get dayNightHint => 'Off: endless dusk.';

  @override
  String clock(String h, String m) {
    return '$h:$m';
  }

  @override
  String get vehTram => 'Tram';

  @override
  String get vehLocomotive => 'Locomotive';

  @override
  String get vehCarriage => 'Carriage';

  @override
  String get msgRailWait => 'Wait until it stops at a stop';

  @override
  String vehicleHp(int hp) {
    return 'HP $hp';
  }

  @override
  String get weatherToggle => 'Weather';

  @override
  String get weatherHint => 'Off: always a clear sky.';

  @override
  String seasonDay(String day, String season) {
    return 'Day $day of $season';
  }

  @override
  String get seasonSpring => 'spring';

  @override
  String get seasonSummer => 'summer';

  @override
  String get seasonAutumn => 'autumn';

  @override
  String get seasonWinter => 'winter';

  @override
  String get skyClear => 'clear';

  @override
  String get skyCloudy => 'cloudy';

  @override
  String get skyRain => 'rain';

  @override
  String get skyStorm => 'storm';

  @override
  String get skyFog => 'fog';

  @override
  String get skySnow => 'snow';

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
    return '$district is yours';
  }

  @override
  String msgDistrictLost(String district) {
    return 'You lost your hold on $district';
  }

  @override
  String msgTribute(String amount) {
    return 'Your districts paid $amount CZK';
  }

  @override
  String get districtsToggle => 'Districts';

  @override
  String districtInfluence(String district, String percent) {
    return '$district · influence $percent %';
  }

  @override
  String get districtOwned => 'yours';

  @override
  String get roleBase => 'Base';

  @override
  String get siteBase0 => 'Linden Garages';

  @override
  String get siteBase1 => 'Old Soda Works';

  @override
  String get siteBase2 => 'Sunny Side Workshops';

  @override
  String get siteBase3 => 'Chestnut Yard';

  @override
  String get itemBuyBase => 'Buy it as your base';

  @override
  String get itemStash => 'Leave your ammunition in the store';

  @override
  String itemUnstash(String count) {
    return 'Take ammunition from the store ($count)';
  }

  @override
  String get itemPark => 'Park the vehicle in the garage';

  @override
  String itemFetch(String vehicle) {
    return 'Take out: $vehicle';
  }

  @override
  String get itemBuildTurret => 'Machine-gun nest on the roof';

  @override
  String get itemBuildMedic => 'Medic at the door';

  @override
  String get itemBuildGarage => 'Third garage stall';

  @override
  String itemGuard(String name) {
    return '$name: guard the base';
  }

  @override
  String itemRecall(String name) {
    return '$name: back to the crew';
  }

  @override
  String get baseOther => 'Your base is elsewhere.';

  @override
  String baseInfo(String used, String stalls, String ammo) {
    return 'Garage $used/$stalls · store $ammo rounds';
  }

  @override
  String get msgDone => 'Done';

  @override
  String get gangName => 'Violet Hand';

  @override
  String msgRaidOnBase(String gang) {
    return '$gang are coming for your base! A minute to get there.';
  }

  @override
  String msgRaidOnDistrict(String gang, String district) {
    return '$gang are coming for $district! A minute to get there.';
  }

  @override
  String get msgRaidStart => 'The raid is on!';

  @override
  String msgRaidRepelled(String amount) {
    return 'Raid beaten off. $amount CZK.';
  }

  @override
  String get msgRaidLostBase => 'The gang plundered your base store.';

  @override
  String msgRaidLostDistrict(String district) {
    return 'The gang took a hold on $district.';
  }

  @override
  String msgGangBeaten(String gang, String amount) {
    return 'The $gang seat has fallen! $amount CZK.';
  }

  @override
  String get itemBuildWall => 'Wall and gate';

  @override
  String mapGangSeat(String gang) {
    return 'Seat of the $gang';
  }

  @override
  String get jobClear => 'Drive the gang out';

  @override
  String get objClear => 'Clear the gang out of the marked corner';

  @override
  String debugPad(String state) {
    return 'Pad: $state';
  }

  @override
  String get btnHandbrake => 'Handbrake';

  @override
  String get padConnected => 'Controller connected · ≡ pause · ⋯ map';

  @override
  String get padDisconnected => 'Controller disconnected, game paused';

  @override
  String get padTitle => 'Controller';

  @override
  String get padHint => 'With a controller connected (Backbone, Xbox, DualSense).';

  @override
  String get padInvertAim => 'Invert aim Y axis';

  @override
  String get padColControl => 'Control';

  @override
  String get padColFoot => 'On foot';

  @override
  String get padColCar => 'In a car';

  @override
  String get padLeftStick => 'Left stick';

  @override
  String get padRightStick => 'Right stick';

  @override
  String get padDpad => 'D-pad';

  @override
  String get padWalk => 'walk';

  @override
  String get padSteer => 'steer, ↓ handbrake';

  @override
  String get padAim => 'aim (snaps to a hostile)';

  @override
  String get padLook => 'look around';

  @override
  String get padThrottle => 'throttle';

  @override
  String get padBrake => 'brake, reverse';

  @override
  String get padPrevNext => '← → weapon, ↑ map, ↓ Info';

  @override
  String get padMapInfo => '↑ map, ↓ Info';

  @override
  String get padNextWeapon => 'next weapon';

  @override
  String get padCarGun => 'Fire (machine gun)';

  @override
  String get padCrew => 'drop / call the crew';

  @override
  String get padPause => 'pause';

  @override
  String get padNone => '–';

  @override
  String get figureLabTitle => 'Figure lab';

  @override
  String get figureLabHint => 'Every move of the figure, slow motion, looks and weapons (tuning)';

  @override
  String get figureLabSlow => 'Slow';

  @override
  String get figureLabLook => 'Another look';

  @override
  String get figureLabWeapon => 'Weapon';

  @override
  String get padSprint => 'sprint';

  @override
  String get padLock => 'lock onto a foe';

  @override
  String get padRotate => 'Landscape with a controller';

  @override
  String padState(String state) {
    return 'State: $state';
  }

  @override
  String get padNoneConnected => 'no controller';

  @override
  String get kbTitle => 'Keyboard and mouse';

  @override
  String get kbDrive => 'throttle, brake, steering';

  @override
  String get kbMouse => 'Mouse';

  @override
  String get kbLeftButton => 'Left button';

  @override
  String get kbWheel => 'Wheel, Q / C, 1–6';

  @override
  String get kbZoomKeys => 'Ctrl + wheel, Page Up / Down, + / −';

  @override
  String get padZoom => 'camera zoom';

  @override
  String get kbSpace => 'Space';

  @override
  String get kbInfo => 'place names';

  @override
  String get fullscreenToggle => 'Fullscreen';

  @override
  String get fullscreenHint => 'F11 or Alt+Enter';

  @override
  String get quipCarjack1 => 'I\'ll borrow this. I\'ll bring it back. Probably.';

  @override
  String get quipCarjack2 => 'Relax, it\'s just a test drive.';

  @override
  String get quipCarjack3 => 'Nice car. Mine now.';

  @override
  String get quipNoAmmo1 => 'Click. That\'s not a good sound.';

  @override
  String get quipNoAmmo2 => 'Out of ammo, still full of confidence.';

  @override
  String get quipNoAmmo3 => 'Empty. Like my fridge on a Monday.';

  @override
  String get quipDied1 => 'That one doesn\'t count.';

  @override
  String get quipDied2 => 'Ow. But stylish.';

  @override
  String get quipDied3 => 'Next time, less dying.';

  @override
  String get quipJobDone1 => 'Done. Didn\'t even break a sweat.';

  @override
  String get quipJobDone2 => 'Another happy customer.';

  @override
  String get quipJobDone3 => 'Professional. Almost.';

  @override
  String get quipJobFailed1 => 'That was just practice.';

  @override
  String get quipJobFailed2 => 'Well… at least nobody was watching.';

  @override
  String get quipJobFailed3 => 'Hm. That didn\'t work out.';

  @override
  String get quipRain1 => 'Great. Rain again.';

  @override
  String get quipRain2 => 'Hanspaulka in the rain. Romantic.';

  @override
  String get quipRain3 => 'Who ordered water?';

  @override
  String get quipSplash1 => 'The river is colder than it looks.';

  @override
  String get quipSplash2 => 'Swimsuit\'s at home, of course.';

  @override
  String get quipDistrictWon1 => 'This district is ours now.';

  @override
  String get quipDistrictWon2 => 'New address, same boss.';

  @override
  String get quipDistrictLost1 => 'We\'ll take that back.';

  @override
  String get quipDistrictLost2 => 'That hurts more than a bullet.';

  @override
  String get quipRaid1 => 'Visitors. Unannounced. How lovely.';

  @override
  String get quipRaid2 => 'Someone\'s coming for our base. Brave.';

  @override
  String get quipCrash1 => 'That pole wasn\'t there before.';

  @override
  String get quipCrash2 => 'The insurance will love this.';

  @override
  String get quipCrash3 => 'Parking sensors would help.';

  @override
  String get quipPaid1 => 'Money is just paper.';

  @override
  String get quipPaid2 => 'Mum wouldn\'t approve.';

  @override
  String get quipPaid3 => 'Retail therapy.';

  @override
  String get quipTram1 => 'The tram always has right of way. Sadly.';

  @override
  String get quipTram2 => 'Tram\'s ringing. I\'m moving.';

  @override
  String get quipIdle1 => 'So, are we just going to stand here?';

  @override
  String get quipIdle2 => 'Hanspaulka won\'t rob itself.';

  @override
  String get quipIdle3 => 'Boring. Lovely, quiet boring.';

  @override
  String get radioHost11 => 'You\'re listening to Hanspaulka FM. Funk nobody can steal.';

  @override
  String get radioHost12 => 'Hanspaulka FM. We play even when nobody\'s listening.';

  @override
  String get radioHost21 => 'Podbaba Rock. Loud, because the neighbours don\'t sleep anyway.';

  @override
  String get radioHost22 => 'This is Podbaba Rock. Guitars, concrete and the river.';

  @override
  String get radioHost31 => 'Baba Lounge. Jazz for slow rides.';

  @override
  String get radioHost32 => 'Baba Lounge. Slow down. Or at least pretend to.';

  @override
  String get radioStation1 => 'Hanspaulka FM';

  @override
  String get radioStation2 => 'Podbaba Rock';

  @override
  String get radioStation3 => 'Baba Lounge';

  @override
  String get radioOff => 'Radio off';

  @override
  String get btnHorn => 'Horn';

  @override
  String get btnRadio => 'Radio';

  @override
  String get soundEffectsVolume => 'Effects';

  @override
  String get soundVoiceVolume => 'Voices';

  @override
  String get soundMusicVolume => 'Music and radio';

  @override
  String get subtitlesToggle => 'Quip subtitles';

  @override
  String get subtitlesHint => 'What the character says also shows as text.';

  @override
  String get msgLowFuel => 'Running out of fuel, the arrow points to a pump';

  @override
  String get msgJerrycan => 'Topped up from the jerrycan';

  @override
  String get itemJerrycan => 'Jerrycan of fuel';

  @override
  String get speedUnit => 'km/h';

  @override
  String get weaponBarHint => 'Tap a weapon, or press 1–6 (1 = fists)';

  @override
  String get tipsTitle => 'Tips';

  @override
  String get tipOffroad => 'Off the road and pavement a car is slower and gets dirty.';

  @override
  String get tipJerrycan =>
      'A jerrycan from the pump is poured in by itself when you get into a car with less than half a tank.';

  @override
  String get tipSpeed => 'The speedometer turns red above the street\'s speed limit.';

  @override
  String get vehPolice => 'Police car';

  @override
  String get rolePolice => 'Police station';

  @override
  String get sitePolice0 => 'Dejvice Police Station';

  @override
  String get sitePolice1 => 'City Police';

  @override
  String get sitePolice2 => 'Hanspaulka Precinct';

  @override
  String get sitePolice3 => 'Podbaba Precinct';

  @override
  String get itemNewPlates => 'New number plates';

  @override
  String get itemPayFine => 'Pay the fine';

  @override
  String get jobAmends => 'Amends';

  @override
  String get objAmendsGet => 'Pick up the gift for the district';

  @override
  String get objAmendsDrop => 'Deliver the gift so the district forgives you';

  @override
  String msgWantedUp(String level) {
    return 'Wanted level $level';
  }

  @override
  String msgWantedDown(String level) {
    return 'The police is losing you, wanted level $level';
  }

  @override
  String get msgWantedGone => 'The police has lost you';

  @override
  String get msgArrested => 'Caught!';

  @override
  String msgSurrendered(String amount) {
    return 'Fine of $amount CZK paid';
  }

  @override
  String msgBribed(String amount) {
    return 'They took the $amount CZK bribe, you are clean';
  }

  @override
  String get msgBribeFailed => 'They refused the bribe! Wanted level up';

  @override
  String get msgFled => 'You run! Wanted level up';

  @override
  String msgSpeedFine(String amount) {
    return 'Speeding fine $amount CZK';
  }

  @override
  String msgCompensation(String amount) {
    return 'Compensation to the family $amount CZK';
  }

  @override
  String msgDistrictHated(String district) {
    return '$district hates you';
  }

  @override
  String get msgMegaphoneCar => 'Police! Stop the vehicle!';

  @override
  String get msgMegaphoneFoot => 'Police! Stop, hands up!';

  @override
  String get msgWantedCleared => 'The police is not after you';

  @override
  String wantedLabel(String level) {
    return 'Wanted level $level of 5';
  }

  @override
  String get arrestTitle => 'Caught';

  @override
  String arrestBody(String level) {
    return 'The police has you. Wanted level $level.';
  }

  @override
  String arrestSurrender(String amount) {
    return 'Give up: $amount CZK fine';
  }

  @override
  String arrestSurrenderAmmo(String amount) {
    return 'Give up: $amount CZK fine, ammunition taken';
  }

  @override
  String arrestBribe(String amount) {
    return 'Bribe: $amount CZK';
  }

  @override
  String arrestBribeShort(String amount) {
    return 'You lack the $amount CZK for a bribe';
  }

  @override
  String get arrestFlee => 'Run';

  @override
  String get arrestHint => 'A bribe may fail, running raises the wanted level.';

  @override
  String get posterWanted => 'WANTED';

  @override
  String get tipPolice =>
      'The police only learns what somebody saw or heard. Out of its sight the wanted level drops; the workshop clears it with a new colour or new plates.';

  @override
  String get tipHated =>
      'A district where you kill people starts to hate you. Only an Amends job from a dispatch makes it right.';

  @override
  String get tipMelee =>
      'Fists are in the first slot: left, right, kick. With a gun in hand you hit with the butt up close. A blow from behind on someone who does not know about you takes them down quietly.';

  @override
  String get tipRoll =>
      'Roll: for a moment nothing hits you. At a fence or a boat the button jumps. Sprint: the stick to its edge, Ctrl, or L3 on a controller; L2 locks onto a foe.';

  @override
  String get wardrobeTitle => 'Wardrobe';

  @override
  String get wardrobeTabLook => 'Look';

  @override
  String get wardrobeTabGang => 'Gang';

  @override
  String get wardrobeTabCrew => 'Crew';

  @override
  String get wardrobeStart => 'Hit the streets';

  @override
  String get wardrobeDone => 'Done';

  @override
  String get wardrobeShuffle => 'Shuffle';

  @override
  String get wardrobeGangName => 'Gang name';

  @override
  String get wardrobeGangDefault => 'Hanspaulka Boys';

  @override
  String get wardrobeColourA => 'Main colour';

  @override
  String get wardrobeColourB => 'Second colour';

  @override
  String get wardrobeEmblem => 'Emblem';

  @override
  String get wardrobeCrewEmpty => 'No crew yet. Hire them at the bar.';

  @override
  String get wardrobeCrewHint => 'The crew wears the gang\'s colours.';

  @override
  String get itemWardrobe => 'Wardrobe';

  @override
  String get itemDressCrew => 'Dress the crew';

  @override
  String get lookGender => 'Gender';

  @override
  String get lookGenderOptions => 'Man,Woman,Androgynous';

  @override
  String get lookEthnicity => 'Origin';

  @override
  String get lookEthnicityOptions =>
      'Mediterranean,Nordic,Latin American,Middle Eastern,South Asian,East Asian,Southeast Asian,African';

  @override
  String get lookBuild => 'Build';

  @override
  String get lookBuildOptions => 'Average,Slim,Athletic,Muscular,Plus size';

  @override
  String get lookHeight => 'Height';

  @override
  String get lookHeightOptions => 'Average,Petite,Tall';

  @override
  String get lookHairStyle => 'Hair';

  @override
  String get lookHairStyleOptions =>
      'Short,Buzz,Bald,Undercut,Mohawk,Bob,Long straight,Curly,Afro,Dreadlocks,Ponytail,Bun';

  @override
  String get lookHairColor => 'Hair colour';

  @override
  String get lookHairColorOptions => 'Dark brown,Black,Brown,Blonde,Platinum,Red,Grey,White,Blue,Pink,Green';

  @override
  String get lookBeard => 'Beard';

  @override
  String get lookBeardOptions => 'Shaved,Stubble,Short,Full beard,Goatee,Moustache';

  @override
  String get lookOutfit => 'Outfit';

  @override
  String get lookOutfitOptions =>
      'Streetwear,Casual,Shirt and jeans,Tank top,Leather,Suit,Knitwear,Sportswear,Punk,Gangsta';

  @override
  String get lookOutfitColor => 'Outfit colour';

  @override
  String get lookOutfitColorOptions => 'Grey,Black,White,Red,Blue,Green,Pink,Purple,Gold,Beige';

  @override
  String get lookHeadwear => 'Headwear';

  @override
  String get lookHeadwearOptions => 'None,Cap,Beanie,Hat,Beret,Headscarf';

  @override
  String get lookGlasses => 'Glasses';

  @override
  String get lookGlassesOptions => 'None,Glasses,Round,Sunglasses';

  @override
  String get btnReload => 'Reload';

  @override
  String itemMagazine(String weapon, String tier) {
    return 'Bigger magazine: $weapon → $tier';
  }

  @override
  String itemFastReload(String weapon, String tier) {
    return 'Faster reload: $weapon → $tier';
  }

  @override
  String get hudReloading => 'reloading';

  @override
  String get tipReload =>
      'An empty magazine reloads by itself. To reload sooner: R, X on a controller, or tap the weapon in the bar.';

  @override
  String get vehRattler => 'Banger';

  @override
  String get vehSports => 'Sports car';

  @override
  String get msgStall => 'The engine died';

  @override
  String get shoutSpot1 => 'Hey, you!';

  @override
  String get shoutSpot2 => 'Over there!';

  @override
  String get shoutSpot3 => 'What are you looking at?';

  @override
  String get shoutSpotAngry1 => 'Now we\'ve got you!';

  @override
  String get shoutSpotAngry2 => 'No way out now!';

  @override
  String get shoutSpotAngry3 => 'You again?';

  @override
  String get shoutFire1 => 'Fire!';

  @override
  String get shoutFire2 => 'Shoot!';

  @override
  String get shoutFire3 => 'Cover me!';

  @override
  String get shoutFireAngry1 => 'Light it up!';

  @override
  String get shoutFireAngry2 => 'Take them down!';

  @override
  String get shoutFireAngry3 => 'No mercy!';

  @override
  String get shoutFlee1 => 'Fall back!';

  @override
  String get shoutFlee2 => 'We\'re out of here!';

  @override
  String get shoutFlee3 => 'Not worth it!';

  @override
  String get wardrobeFace => 'Face';

  @override
  String get wardrobeImport => 'Import from Avatar';

  @override
  String get wardrobeImportBad => 'That is not an Avatar character pack (.rajon).';

  @override
  String wardrobeImported(String name) {
    return '$name is in the wardrobe.';
  }

  @override
  String get wardrobeOwnFace => 'Own';

  @override
  String get wardrobeNoFace => 'No face';

  @override
  String get msgPlayerJoined => 'Player 2 is in.';

  @override
  String get msgPlayerLeft => 'Player 2 left.';

  @override
  String get msgRegrouped => 'Player 2 got too far and is back beside you.';

  @override
  String get msgPassenger => 'Riding together: the passenger can shoot.';

  @override
  String hudPlayer(String n) {
    return 'Player $n';
  }

  @override
  String get pauseJoin => 'Add player 2';

  @override
  String get pauseJoinHint => 'Plays on a controller; a second controller also joins with ≡.';

  @override
  String get pauseLeave => 'Remove player 2';

  @override
  String get joinNoPad => 'Connect a controller for player 2.';

  @override
  String get netTitle => 'Play over the network';

  @override
  String get netIntro =>
      '2–8 players in one Hanspaulka, everyone on their own device. One opens a room, the others enter its code.';

  @override
  String get netName => 'Your name';

  @override
  String get netCreate => 'Open a room';

  @override
  String get netCode => 'Room code';

  @override
  String get netJoin => 'Join';

  @override
  String get netCopy => 'Copy the code';

  @override
  String get netShare => 'Send the code to your friends.';

  @override
  String get netHost => 'Host';

  @override
  String get netYou => 'you';

  @override
  String get netStart => 'Start';

  @override
  String get netNeedMore => 'Waiting for another player';

  @override
  String get netWaitHost => 'Waiting for the host to start.';

  @override
  String get netLeave => 'Leave the game';

  @override
  String get netConnecting => 'Connecting…';

  @override
  String get netOffline => 'The server cannot be reached. Check your connection.';

  @override
  String get netVersion => 'The others have another version of the game. Update it everywhere.';

  @override
  String get netNotFound => 'There is no such room. Check the code.';

  @override
  String get netFull => 'The room is full.';

  @override
  String get netRunning => 'The game has already started.';

  @override
  String get netBusy => 'The server is full, try again later.';

  @override
  String get netLost => 'The connection was lost.';

  @override
  String get netCreateLan => 'Open over Wi-Fi without the internet';

  @override
  String get netLanHint =>
      'Without the internet, the same Wi-Fi or a hotspot from one of you is enough. The host must stay in the app, the game runs through their device.';

  @override
  String get netShareLan => 'Tell the code to players on the same Wi-Fi. Keep the app open.';

  @override
  String netOtherCodes(String codes) {
    return 'Cannot connect? Try: $codes';
  }

  @override
  String get netNoWifi => 'This device is on no Wi-Fi. Connect it or turn on a hotspot.';

  @override
  String get netLanOffline =>
      'The host\'s device does not answer. You must be on the same Wi-Fi, and the app needs access to the local network.';

  @override
  String get netOverTitle => 'The game is over';

  @override
  String get netDrifted => 'The game no longer runs the same for everyone. Better start again.';

  @override
  String netPlayerLeft(String name) {
    return '$name left';
  }

  @override
  String netWaitingFor(String name) {
    return 'Waiting for $name';
  }

  @override
  String get statsToggle => 'Anonymous statistics';

  @override
  String get statsHint => 'Counts of what gets used, no identifier and nothing personal.';

  @override
  String get rateApp => 'Rate the game';

  @override
  String get contactAuthor => 'Write to the author';

  @override
  String get modeFree => 'Free ride';

  @override
  String get modeFreeHint => 'The whole town, with shared jobs and police.';

  @override
  String get modeSpy => 'Spies';

  @override
  String get spyDistrict => 'District';

  @override
  String get spyRules =>
      'You look like any walker, and so do the other players. Find them and take them down from behind (2 points, otherwise 1). Blend in: you walk the pavement like the rest. Killing a walker costs a point and everybody sees you for 10 s.';

  @override
  String get btnBlend => 'Blend in';

  @override
  String get spyHidden => 'blended in';

  @override
  String get spyOpen => 'standing out';

  @override
  String spySeen(String seconds) {
    return 'everybody sees you: $seconds s';
  }

  @override
  String get spyOutside => 'go back to the area';

  @override
  String get spyOver => 'End of the round';

  @override
  String spyNext(String seconds) {
    return 'End of the round · next in $seconds s';
  }

  @override
  String spyWins(String count) {
    return 'rounds won: $count';
  }

  @override
  String msgSpyRound(String round) {
    return 'Round $round: find the other players';
  }

  @override
  String msgSpyKill(String killer, String victim, String points) {
    return '$killer → $victim (+$points)';
  }

  @override
  String msgSpyOut(String victim) {
    return '$victim: out, no points';
  }

  @override
  String msgSpyWrong(String name) {
    return '$name: that was just a walker';
  }

  @override
  String get msgSpyBlend => 'You blend in';

  @override
  String get msgSpyNoWalk => 'No pavement nearby';
}
