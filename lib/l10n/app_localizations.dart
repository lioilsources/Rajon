import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'app_localizations_cs.dart';
import 'app_localizations_en.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'l10n/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AppLocalizations.localizationsDelegates,
///   supportedLocales: AppLocalizations.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the AppLocalizations.supportedLocales
/// property.
abstract class AppLocalizations {
  AppLocalizations(String locale) : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppLocalizations of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations)!;
  }

  static const LocalizationsDelegate<AppLocalizations> delegate = _AppLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegates.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates = <LocalizationsDelegate<dynamic>>[
    delegate,
    ...GlobalMaterialLocalizations.delegates,
  ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[Locale('cs'), Locale('en')];

  /// No description provided for @appTitle.
  ///
  /// In en, this message translates to:
  /// **'Rajón'**
  String get appTitle;

  /// No description provided for @titleKicker.
  ///
  /// In en, this message translates to:
  /// **'HANSPAULKA'**
  String get titleKicker;

  /// No description provided for @titleTagline.
  ///
  /// In en, this message translates to:
  /// **'Step out of the car, take the jobs and gather a crew. The neighbourhood remembers.'**
  String get titleTagline;

  /// No description provided for @playButton.
  ///
  /// In en, this message translates to:
  /// **'Play'**
  String get playButton;

  /// No description provided for @aboutButton.
  ///
  /// In en, this message translates to:
  /// **'About'**
  String get aboutButton;

  /// No description provided for @aboutTitle.
  ///
  /// In en, this message translates to:
  /// **'About Rajón'**
  String get aboutTitle;

  /// No description provided for @aboutBody.
  ///
  /// In en, this message translates to:
  /// **'Map data © OpenStreetMap contributors, available under the Open Database License. Kasandra voice © Ondřej Šimek, CC BY 4.0. Sounds and music were made for this game.'**
  String get aboutBody;

  /// No description provided for @closeButton.
  ///
  /// In en, this message translates to:
  /// **'Close'**
  String get closeButton;

  /// No description provided for @backButton.
  ///
  /// In en, this message translates to:
  /// **'Back'**
  String get backButton;

  /// No description provided for @debugOverlay.
  ///
  /// In en, this message translates to:
  /// **'{fps} fps · step {stepMs} ms · draw {drawMs} ms'**
  String debugOverlay(String fps, String stepMs, String drawMs);

  /// No description provided for @loadingMap.
  ///
  /// In en, this message translates to:
  /// **'Loading the map…'**
  String get loadingMap;

  /// No description provided for @mapTitle.
  ///
  /// In en, this message translates to:
  /// **'Map'**
  String get mapTitle;

  /// No description provided for @mapButton.
  ///
  /// In en, this message translates to:
  /// **'Map'**
  String get mapButton;

  /// No description provided for @osmAttribution.
  ///
  /// In en, this message translates to:
  /// **'© OpenStreetMap contributors'**
  String get osmAttribution;

  /// No description provided for @debugFly.
  ///
  /// In en, this message translates to:
  /// **'Fly'**
  String get debugFly;

  /// Debug overlay: map tiles loaded and buildings drawn.
  ///
  /// In en, this message translates to:
  /// **'{tiles} tiles · {buildings} buildings'**
  String debugMap(int tiles, int buildings);

  /// No description provided for @settingsButton.
  ///
  /// In en, this message translates to:
  /// **'Settings'**
  String get settingsButton;

  /// No description provided for @settingsTitle.
  ///
  /// In en, this message translates to:
  /// **'Settings'**
  String get settingsTitle;

  /// No description provided for @schemeLabel.
  ///
  /// In en, this message translates to:
  /// **'Controls'**
  String get schemeLabel;

  /// No description provided for @schemeA.
  ///
  /// In en, this message translates to:
  /// **'A: stick and buttons'**
  String get schemeA;

  /// No description provided for @schemeB.
  ///
  /// In en, this message translates to:
  /// **'B: two sticks'**
  String get schemeB;

  /// No description provided for @schemeHint.
  ///
  /// In en, this message translates to:
  /// **'Look around: drag across the map. On a keyboard, Shift and a direction.'**
  String get schemeHint;

  /// Setting: how wide the camera sees
  ///
  /// In en, this message translates to:
  /// **'Camera view'**
  String get zoomLabel;

  /// Hint under the camera view setting
  ///
  /// In en, this message translates to:
  /// **'How much of the city you see around you. During play: Ctrl + wheel, Page Up / Page Down, two fingers on the screen or R3 on a controller.'**
  String get zoomHint;

  /// No description provided for @heightLabel.
  ///
  /// In en, this message translates to:
  /// **'Building height'**
  String get heightLabel;

  /// No description provided for @heightValue.
  ///
  /// In en, this message translates to:
  /// **'{percent} %'**
  String heightValue(int percent);

  /// No description provided for @heightHint.
  ///
  /// In en, this message translates to:
  /// **'How tall the tallest buildings are drawn. Lower shows more of the street.'**
  String get heightHint;

  /// No description provided for @btnVehicle.
  ///
  /// In en, this message translates to:
  /// **'Car'**
  String get btnVehicle;

  /// No description provided for @btnJump.
  ///
  /// In en, this message translates to:
  /// **'Roll'**
  String get btnJump;

  /// No description provided for @btnDeck.
  ///
  /// In en, this message translates to:
  /// **'Deck'**
  String get btnDeck;

  /// No description provided for @ammoNone.
  ///
  /// In en, this message translates to:
  /// **'–'**
  String get ammoNone;

  /// No description provided for @money.
  ///
  /// In en, this message translates to:
  /// **'CZK {amount}'**
  String money(String amount);

  /// No description provided for @vehicleStatus.
  ///
  /// In en, this message translates to:
  /// **'HP {hp} · fuel {fuel} %'**
  String vehicleStatus(int hp, int fuel);

  /// No description provided for @vehCompact.
  ///
  /// In en, this message translates to:
  /// **'Key'**
  String get vehCompact;

  /// No description provided for @vehSedan.
  ///
  /// In en, this message translates to:
  /// **'Distance'**
  String get vehSedan;

  /// No description provided for @vehTaxi.
  ///
  /// In en, this message translates to:
  /// **'Relay'**
  String get vehTaxi;

  /// No description provided for @vehVan.
  ///
  /// In en, this message translates to:
  /// **'Crate'**
  String get vehVan;

  /// No description provided for @vehBus.
  ///
  /// In en, this message translates to:
  /// **'Galleon'**
  String get vehBus;

  /// No description provided for @vehTruck.
  ///
  /// In en, this message translates to:
  /// **'Flatbed'**
  String get vehTruck;

  /// No description provided for @vehLorry.
  ///
  /// In en, this message translates to:
  /// **'Hauler'**
  String get vehLorry;

  /// No description provided for @vehTankSmall.
  ///
  /// In en, this message translates to:
  /// **'Ant'**
  String get vehTankSmall;

  /// No description provided for @vehTankLarge.
  ///
  /// In en, this message translates to:
  /// **'Steel'**
  String get vehTankLarge;

  /// No description provided for @vehBoat.
  ///
  /// In en, this message translates to:
  /// **'Barge'**
  String get vehBoat;

  /// No description provided for @vehFerry.
  ///
  /// In en, this message translates to:
  /// **'Ferry'**
  String get vehFerry;

  /// No description provided for @msgBoarded.
  ///
  /// In en, this message translates to:
  /// **'You got in: {name}'**
  String msgBoarded(String name);

  /// No description provided for @msgLeft.
  ///
  /// In en, this message translates to:
  /// **'You got out'**
  String get msgLeft;

  /// No description provided for @msgNoVehicle.
  ///
  /// In en, this message translates to:
  /// **'No vehicle nearby'**
  String get msgNoVehicle;

  /// No description provided for @msgDockFirst.
  ///
  /// In en, this message translates to:
  /// **'Pull up to the shore'**
  String get msgDockFirst;

  /// No description provided for @msgSplash.
  ///
  /// In en, this message translates to:
  /// **'Not into the water'**
  String get msgSplash;

  /// No description provided for @msgEmptyTank.
  ///
  /// In en, this message translates to:
  /// **'Empty tank'**
  String get msgEmptyTank;

  /// No description provided for @msgOnDeck.
  ///
  /// In en, this message translates to:
  /// **'You are on deck'**
  String get msgOnDeck;

  /// No description provided for @msgAtHelm.
  ///
  /// In en, this message translates to:
  /// **'You are at the helm'**
  String get msgAtHelm;

  /// No description provided for @msgCarjacked.
  ///
  /// In en, this message translates to:
  /// **'The driver ran off. The car is yours.'**
  String get msgCarjacked;

  /// No description provided for @weaponFists.
  ///
  /// In en, this message translates to:
  /// **'Fists'**
  String get weaponFists;

  /// No description provided for @weaponPistol.
  ///
  /// In en, this message translates to:
  /// **'Pistol'**
  String get weaponPistol;

  /// No description provided for @weaponSmg.
  ///
  /// In en, this message translates to:
  /// **'SMG'**
  String get weaponSmg;

  /// No description provided for @weaponGrenade.
  ///
  /// In en, this message translates to:
  /// **'Grenades'**
  String get weaponGrenade;

  /// No description provided for @weaponRocket.
  ///
  /// In en, this message translates to:
  /// **'Rocket launcher'**
  String get weaponRocket;

  /// No description provided for @weaponFlamer.
  ///
  /// In en, this message translates to:
  /// **'Flamethrower'**
  String get weaponFlamer;

  /// No description provided for @weaponMg.
  ///
  /// In en, this message translates to:
  /// **'Machine gun'**
  String get weaponMg;

  /// No description provided for @weaponCannon.
  ///
  /// In en, this message translates to:
  /// **'Cannon'**
  String get weaponCannon;

  /// No description provided for @weaponVest.
  ///
  /// In en, this message translates to:
  /// **'Vest'**
  String get weaponVest;

  /// No description provided for @btnFire.
  ///
  /// In en, this message translates to:
  /// **'Fire'**
  String get btnFire;

  /// No description provided for @btnWeapon.
  ///
  /// In en, this message translates to:
  /// **'Weapon'**
  String get btnWeapon;

  /// No description provided for @btnMine.
  ///
  /// In en, this message translates to:
  /// **'Mine'**
  String get btnMine;

  /// No description provided for @btnDrop.
  ///
  /// In en, this message translates to:
  /// **'Drop off'**
  String get btnDrop;

  /// No description provided for @msgNoAmmo.
  ///
  /// In en, this message translates to:
  /// **'No ammo: {weapon}'**
  String msgNoAmmo(String weapon);

  /// No description provided for @msgBurning.
  ///
  /// In en, this message translates to:
  /// **'It is burning! Get out and stand back'**
  String get msgBurning;

  /// No description provided for @msgCrewDown.
  ///
  /// In en, this message translates to:
  /// **'A crew member is down'**
  String get msgCrewDown;

  /// No description provided for @msgDied.
  ///
  /// In en, this message translates to:
  /// **'You were knocked out. Back at the start.'**
  String get msgDied;

  /// No description provided for @msgMineLimit.
  ///
  /// In en, this message translates to:
  /// **'Five mines are already down'**
  String get msgMineLimit;

  /// No description provided for @msgPickedUp.
  ///
  /// In en, this message translates to:
  /// **'Picked up: {weapon}'**
  String msgPickedUp(String weapon);

  /// No description provided for @debugArmor.
  ///
  /// In en, this message translates to:
  /// **'Plating'**
  String get debugArmor;

  /// No description provided for @debugRepair.
  ///
  /// In en, this message translates to:
  /// **'Repair'**
  String get debugRepair;

  /// No description provided for @debugCrew.
  ///
  /// In en, this message translates to:
  /// **'+ crew'**
  String get debugCrew;

  /// No description provided for @roleDispatch.
  ///
  /// In en, this message translates to:
  /// **'Dispatch'**
  String get roleDispatch;

  /// No description provided for @siteDispatch0.
  ///
  /// In en, this message translates to:
  /// **'Antenna Dispatch'**
  String get siteDispatch0;

  /// No description provided for @siteDispatch1.
  ///
  /// In en, this message translates to:
  /// **'Noticeboard Dispatch'**
  String get siteDispatch1;

  /// No description provided for @siteDispatch2.
  ///
  /// In en, this message translates to:
  /// **'Lookout Dispatch'**
  String get siteDispatch2;

  /// No description provided for @roleFuel.
  ///
  /// In en, this message translates to:
  /// **'Fuel'**
  String get roleFuel;

  /// No description provided for @siteFuel0.
  ///
  /// In en, this message translates to:
  /// **'Pump Corner Fuel'**
  String get siteFuel0;

  /// No description provided for @siteFuel1.
  ///
  /// In en, this message translates to:
  /// **'Jerrycan Fuel'**
  String get siteFuel1;

  /// No description provided for @siteFuel2.
  ///
  /// In en, this message translates to:
  /// **'Express Fuel'**
  String get siteFuel2;

  /// No description provided for @siteFuel3.
  ///
  /// In en, this message translates to:
  /// **'Hilltop Fuel'**
  String get siteFuel3;

  /// No description provided for @roleWorkshop.
  ///
  /// In en, this message translates to:
  /// **'Workshop'**
  String get roleWorkshop;

  /// No description provided for @siteWorkshop0.
  ///
  /// In en, this message translates to:
  /// **'Jack Workshop'**
  String get siteWorkshop0;

  /// No description provided for @siteWorkshop1.
  ///
  /// In en, this message translates to:
  /// **'Spanner Workshop'**
  String get siteWorkshop1;

  /// No description provided for @siteWorkshop2.
  ///
  /// In en, this message translates to:
  /// **'Sheet Metal Workshop'**
  String get siteWorkshop2;

  /// No description provided for @siteWorkshop3.
  ///
  /// In en, this message translates to:
  /// **'Gate Workshop'**
  String get siteWorkshop3;

  /// No description provided for @roleBistro.
  ///
  /// In en, this message translates to:
  /// **'Bistro'**
  String get roleBistro;

  /// No description provided for @siteBistro0.
  ///
  /// In en, this message translates to:
  /// **'Schnitzel Bistro'**
  String get siteBistro0;

  /// No description provided for @siteBistro1.
  ///
  /// In en, this message translates to:
  /// **'Pocket Bistro'**
  String get siteBistro1;

  /// No description provided for @siteBistro2.
  ///
  /// In en, this message translates to:
  /// **'Corner Bistro'**
  String get siteBistro2;

  /// No description provided for @siteBistro3.
  ///
  /// In en, this message translates to:
  /// **'Casserole Bistro'**
  String get siteBistro3;

  /// No description provided for @siteBistro4.
  ///
  /// In en, this message translates to:
  /// **'Below Baba Bistro'**
  String get siteBistro4;

  /// No description provided for @siteBistro5.
  ///
  /// In en, this message translates to:
  /// **'Sausage Bistro'**
  String get siteBistro5;

  /// No description provided for @roleBar.
  ///
  /// In en, this message translates to:
  /// **'Crew bar'**
  String get roleBar;

  /// No description provided for @siteBar0.
  ///
  /// In en, this message translates to:
  /// **'Crew Bar Anchor'**
  String get siteBar0;

  /// No description provided for @siteBar1.
  ///
  /// In en, this message translates to:
  /// **'Crew Bar Neon'**
  String get siteBar1;

  /// No description provided for @siteBar2.
  ///
  /// In en, this message translates to:
  /// **'Crew Bar Barrel'**
  String get siteBar2;

  /// No description provided for @siteBar3.
  ///
  /// In en, this message translates to:
  /// **'Crew Bar Boatman'**
  String get siteBar3;

  /// No description provided for @roleArmory.
  ///
  /// In en, this message translates to:
  /// **'Armoury'**
  String get roleArmory;

  /// No description provided for @siteArmory0.
  ///
  /// In en, this message translates to:
  /// **'Grille Armoury'**
  String get siteArmory0;

  /// No description provided for @siteArmory1.
  ///
  /// In en, this message translates to:
  /// **'Shopfront Armoury'**
  String get siteArmory1;

  /// No description provided for @siteArmory2.
  ///
  /// In en, this message translates to:
  /// **'Safety Catch Armoury'**
  String get siteArmory2;

  /// No description provided for @roleHarbour.
  ///
  /// In en, this message translates to:
  /// **'Harbour'**
  String get roleHarbour;

  /// No description provided for @siteHarbour0.
  ///
  /// In en, this message translates to:
  /// **'Current Harbour'**
  String get siteHarbour0;

  /// No description provided for @siteHarbour1.
  ///
  /// In en, this message translates to:
  /// **'Footbridge Harbour'**
  String get siteHarbour1;

  /// No description provided for @siteHarbour2.
  ///
  /// In en, this message translates to:
  /// **'Ripple Harbour'**
  String get siteHarbour2;

  /// No description provided for @siteHarbour3.
  ///
  /// In en, this message translates to:
  /// **'Mooring Harbour'**
  String get siteHarbour3;

  /// No description provided for @mapLegend.
  ///
  /// In en, this message translates to:
  /// **'Legend'**
  String get mapLegend;

  /// No description provided for @itemFood.
  ///
  /// In en, this message translates to:
  /// **'Hot meal (+40 health)'**
  String get itemFood;

  /// No description provided for @itemVest.
  ///
  /// In en, this message translates to:
  /// **'Vest'**
  String get itemVest;

  /// No description provided for @itemAmmo.
  ///
  /// In en, this message translates to:
  /// **'Ammo: {weapon}'**
  String itemAmmo(String weapon);

  /// No description provided for @itemRefuel.
  ///
  /// In en, this message translates to:
  /// **'Fill the tank'**
  String get itemRefuel;

  /// No description provided for @itemRepair.
  ///
  /// In en, this message translates to:
  /// **'Repair'**
  String get itemRepair;

  /// No description provided for @itemPlate.
  ///
  /// In en, this message translates to:
  /// **'Armour plating'**
  String get itemPlate;

  /// No description provided for @itemWash.
  ///
  /// In en, this message translates to:
  /// **'Wash'**
  String get itemWash;

  /// No description provided for @itemPaint.
  ///
  /// In en, this message translates to:
  /// **'Repaint'**
  String get itemPaint;

  /// No description provided for @itemRecruit.
  ///
  /// In en, this message translates to:
  /// **'Hire a crew member'**
  String get itemRecruit;

  /// No description provided for @msgPaid.
  ///
  /// In en, this message translates to:
  /// **'Paid {amount} CZK'**
  String msgPaid(String amount);

  /// No description provided for @msgNoMoney.
  ///
  /// In en, this message translates to:
  /// **'{amount} CZK short'**
  String msgNoMoney(String amount);

  /// No description provided for @msgNotHere.
  ///
  /// In en, this message translates to:
  /// **'Not sold here'**
  String get msgNotHere;

  /// No description provided for @msgNotNeeded.
  ///
  /// In en, this message translates to:
  /// **'Not needed now'**
  String get msgNotNeeded;

  /// No description provided for @msgNeedVehicle.
  ///
  /// In en, this message translates to:
  /// **'Drive in first'**
  String get msgNeedVehicle;

  /// No description provided for @msgCannot.
  ///
  /// In en, this message translates to:
  /// **'Not for this vehicle'**
  String get msgCannot;

  /// No description provided for @placeOpen.
  ///
  /// In en, this message translates to:
  /// **'Enter: {name}'**
  String placeOpen(String name);

  /// No description provided for @placeNothing.
  ///
  /// In en, this message translates to:
  /// **'Nothing to buy here yet.'**
  String get placeNothing;

  /// No description provided for @placeClose.
  ///
  /// In en, this message translates to:
  /// **'Close'**
  String get placeClose;

  /// No description provided for @msgDiedFine.
  ///
  /// In en, this message translates to:
  /// **'You came round at the bistro. Fine {amount} CZK.'**
  String msgDiedFine(String amount);

  /// No description provided for @jobTaxi.
  ///
  /// In en, this message translates to:
  /// **'Taxi'**
  String get jobTaxi;

  /// No description provided for @jobDeliver.
  ///
  /// In en, this message translates to:
  /// **'Parcel'**
  String get jobDeliver;

  /// No description provided for @jobHit.
  ///
  /// In en, this message translates to:
  /// **'Hit'**
  String get jobHit;

  /// No description provided for @jobProtect.
  ///
  /// In en, this message translates to:
  /// **'Bodyguard'**
  String get jobProtect;

  /// No description provided for @jobBomb.
  ///
  /// In en, this message translates to:
  /// **'Charge'**
  String get jobBomb;

  /// No description provided for @jobOfferLine.
  ///
  /// In en, this message translates to:
  /// **'{job} · {distance} m · {reward} CZK'**
  String jobOfferLine(String job, String distance, String reward);

  /// No description provided for @jobTake.
  ///
  /// In en, this message translates to:
  /// **'Take'**
  String get jobTake;

  /// No description provided for @jobCancel.
  ///
  /// In en, this message translates to:
  /// **'Drop the job'**
  String get jobCancel;

  /// No description provided for @jobBusy.
  ///
  /// In en, this message translates to:
  /// **'You already have a job.'**
  String get jobBusy;

  /// No description provided for @jobsTitle.
  ///
  /// In en, this message translates to:
  /// **'Jobs'**
  String get jobsTitle;

  /// No description provided for @objTaxiPick.
  ///
  /// In en, this message translates to:
  /// **'Pick up the fare at the marker'**
  String get objTaxiPick;

  /// No description provided for @objTaxiRide.
  ///
  /// In en, this message translates to:
  /// **'Drive the fare to the marker'**
  String get objTaxiRide;

  /// No description provided for @objDeliverGet.
  ///
  /// In en, this message translates to:
  /// **'Collect the parcel at the marker'**
  String get objDeliverGet;

  /// No description provided for @objDeliverDrop.
  ///
  /// In en, this message translates to:
  /// **'Deliver the parcel to the marker'**
  String get objDeliverDrop;

  /// No description provided for @objHit.
  ///
  /// In en, this message translates to:
  /// **'Take down the marked target'**
  String get objHit;

  /// No description provided for @objProtectGo.
  ///
  /// In en, this message translates to:
  /// **'Get to the client'**
  String get objProtectGo;

  /// No description provided for @objProtectGuard.
  ///
  /// In en, this message translates to:
  /// **'Keep the client alive: {seconds} s'**
  String objProtectGuard(String seconds);

  /// No description provided for @objBombGo.
  ///
  /// In en, this message translates to:
  /// **'Hold Act at the marker to plant the charge'**
  String get objBombGo;

  /// No description provided for @objBombRun.
  ///
  /// In en, this message translates to:
  /// **'Run! It blows in {seconds} s'**
  String objBombRun(String seconds);

  /// No description provided for @msgJobTaken.
  ///
  /// In en, this message translates to:
  /// **'Job taken: {job}'**
  String msgJobTaken(String job);

  /// No description provided for @msgJobDone.
  ///
  /// In en, this message translates to:
  /// **'Job done. {amount} CZK.'**
  String msgJobDone(String amount);

  /// No description provided for @msgJobFailed.
  ///
  /// In en, this message translates to:
  /// **'The job is off.'**
  String get msgJobFailed;

  /// No description provided for @msgNoSeat.
  ///
  /// In en, this message translates to:
  /// **'No free seat. Drop the crew off.'**
  String get msgNoSeat;

  /// No description provided for @msgFareIn.
  ///
  /// In en, this message translates to:
  /// **'The fare is in. Drive to the marker.'**
  String get msgFareIn;

  /// No description provided for @msgParcelIn.
  ///
  /// In en, this message translates to:
  /// **'Parcel on board.'**
  String get msgParcelIn;

  /// No description provided for @msgGuardStart.
  ///
  /// In en, this message translates to:
  /// **'They are coming. Stay close.'**
  String get msgGuardStart;

  /// No description provided for @msgBombSet.
  ///
  /// In en, this message translates to:
  /// **'Charge set. Run!'**
  String get msgBombSet;

  /// No description provided for @btnAct.
  ///
  /// In en, this message translates to:
  /// **'Act'**
  String get btnAct;

  /// No description provided for @newGameButton.
  ///
  /// In en, this message translates to:
  /// **'New game'**
  String get newGameButton;

  /// No description provided for @msgRoofUp.
  ///
  /// In en, this message translates to:
  /// **'On the roof. Act at the stairs takes you down.'**
  String get msgRoofUp;

  /// No description provided for @msgRoofDown.
  ///
  /// In en, this message translates to:
  /// **'Back on the ground'**
  String get msgRoofDown;

  /// No description provided for @msgRoofFall.
  ///
  /// In en, this message translates to:
  /// **'Ouch! That was a long way down.'**
  String get msgRoofFall;

  /// No description provided for @msgTakedown.
  ///
  /// In en, this message translates to:
  /// **'Taken down quietly.'**
  String get msgTakedown;

  /// No description provided for @pauseTitle.
  ///
  /// In en, this message translates to:
  /// **'Pause'**
  String get pauseTitle;

  /// No description provided for @infoToggle.
  ///
  /// In en, this message translates to:
  /// **'Info'**
  String get infoToggle;

  /// No description provided for @infoHint.
  ///
  /// In en, this message translates to:
  /// **'Place names over the buildings'**
  String get infoHint;

  /// No description provided for @resumeButton.
  ///
  /// In en, this message translates to:
  /// **'Carry on'**
  String get resumeButton;

  /// No description provided for @quitButton.
  ///
  /// In en, this message translates to:
  /// **'To the title (the game is saved)'**
  String get quitButton;

  /// No description provided for @soundToggle.
  ///
  /// In en, this message translates to:
  /// **'Sound'**
  String get soundToggle;

  /// No description provided for @vibrationToggle.
  ///
  /// In en, this message translates to:
  /// **'Vibration'**
  String get vibrationToggle;

  /// No description provided for @itemTrain.
  ///
  /// In en, this message translates to:
  /// **'Training: {name} → level {level}'**
  String itemTrain(String name, String level);

  /// No description provided for @itemArm.
  ///
  /// In en, this message translates to:
  /// **'SMG for {name}'**
  String itemArm(String name);

  /// No description provided for @itemDismiss.
  ///
  /// In en, this message translates to:
  /// **'Let {name} go'**
  String itemDismiss(String name);

  /// No description provided for @itemRejoin.
  ///
  /// In en, this message translates to:
  /// **'Take {name} back (level {level})'**
  String itemRejoin(String name, String level);

  /// No description provided for @itemUpgrade.
  ///
  /// In en, this message translates to:
  /// **'Upgrade: {weapon} → {tier}'**
  String itemUpgrade(String weapon, String tier);

  /// No description provided for @priceFree.
  ///
  /// In en, this message translates to:
  /// **'free'**
  String get priceFree;

  /// No description provided for @reputation.
  ///
  /// In en, this message translates to:
  /// **'Reputation {value}'**
  String reputation(String value);

  /// No description provided for @msgCrewLevel.
  ///
  /// In en, this message translates to:
  /// **'{name} reached level {level}'**
  String msgCrewLevel(String name, String level);

  /// No description provided for @msgCrewBack.
  ///
  /// In en, this message translates to:
  /// **'{name} is waiting at the bar'**
  String msgCrewBack(String name);

  /// No description provided for @dayNightToggle.
  ///
  /// In en, this message translates to:
  /// **'Day and night'**
  String get dayNightToggle;

  /// No description provided for @dayNightHint.
  ///
  /// In en, this message translates to:
  /// **'Off: endless dusk.'**
  String get dayNightHint;

  /// No description provided for @clock.
  ///
  /// In en, this message translates to:
  /// **'{h}:{m}'**
  String clock(String h, String m);

  /// No description provided for @vehTram.
  ///
  /// In en, this message translates to:
  /// **'Tram'**
  String get vehTram;

  /// No description provided for @vehLocomotive.
  ///
  /// In en, this message translates to:
  /// **'Locomotive'**
  String get vehLocomotive;

  /// No description provided for @vehCarriage.
  ///
  /// In en, this message translates to:
  /// **'Carriage'**
  String get vehCarriage;

  /// No description provided for @msgRailWait.
  ///
  /// In en, this message translates to:
  /// **'Wait until it stops at a stop'**
  String get msgRailWait;

  /// No description provided for @vehicleHp.
  ///
  /// In en, this message translates to:
  /// **'HP {hp}'**
  String vehicleHp(int hp);

  /// No description provided for @weatherToggle.
  ///
  /// In en, this message translates to:
  /// **'Weather'**
  String get weatherToggle;

  /// No description provided for @weatherHint.
  ///
  /// In en, this message translates to:
  /// **'Off: always a clear sky.'**
  String get weatherHint;

  /// No description provided for @seasonDay.
  ///
  /// In en, this message translates to:
  /// **'Day {day} of {season}'**
  String seasonDay(String day, String season);

  /// No description provided for @seasonSpring.
  ///
  /// In en, this message translates to:
  /// **'spring'**
  String get seasonSpring;

  /// No description provided for @seasonSummer.
  ///
  /// In en, this message translates to:
  /// **'summer'**
  String get seasonSummer;

  /// No description provided for @seasonAutumn.
  ///
  /// In en, this message translates to:
  /// **'autumn'**
  String get seasonAutumn;

  /// No description provided for @seasonWinter.
  ///
  /// In en, this message translates to:
  /// **'winter'**
  String get seasonWinter;

  /// No description provided for @skyClear.
  ///
  /// In en, this message translates to:
  /// **'clear'**
  String get skyClear;

  /// No description provided for @skyCloudy.
  ///
  /// In en, this message translates to:
  /// **'cloudy'**
  String get skyCloudy;

  /// No description provided for @skyRain.
  ///
  /// In en, this message translates to:
  /// **'rain'**
  String get skyRain;

  /// No description provided for @skyStorm.
  ///
  /// In en, this message translates to:
  /// **'storm'**
  String get skyStorm;

  /// No description provided for @skyFog.
  ///
  /// In en, this message translates to:
  /// **'fog'**
  String get skyFog;

  /// No description provided for @skySnow.
  ///
  /// In en, this message translates to:
  /// **'snow'**
  String get skySnow;

  /// No description provided for @districtDejvice.
  ///
  /// In en, this message translates to:
  /// **'Dejvice'**
  String get districtDejvice;

  /// No description provided for @districtHanspaulka.
  ///
  /// In en, this message translates to:
  /// **'Hanspaulka'**
  String get districtHanspaulka;

  /// No description provided for @districtOrechovka.
  ///
  /// In en, this message translates to:
  /// **'Ořechovka'**
  String get districtOrechovka;

  /// No description provided for @districtSarka.
  ///
  /// In en, this message translates to:
  /// **'Šárka'**
  String get districtSarka;

  /// No description provided for @districtLysolaje.
  ///
  /// In en, this message translates to:
  /// **'Lysolaje'**
  String get districtLysolaje;

  /// No description provided for @districtBaba.
  ///
  /// In en, this message translates to:
  /// **'Baba'**
  String get districtBaba;

  /// No description provided for @districtPodbaba.
  ///
  /// In en, this message translates to:
  /// **'Podbaba'**
  String get districtPodbaba;

  /// No description provided for @districtPodhori.
  ///
  /// In en, this message translates to:
  /// **'Podhoří'**
  String get districtPodhori;

  /// No description provided for @districtBubenec.
  ///
  /// In en, this message translates to:
  /// **'Nový Bubeneč'**
  String get districtBubenec;

  /// No description provided for @districtOldBubenec.
  ///
  /// In en, this message translates to:
  /// **'Starý Bubeneč'**
  String get districtOldBubenec;

  /// No description provided for @msgDistrictWon.
  ///
  /// In en, this message translates to:
  /// **'{district} is yours'**
  String msgDistrictWon(String district);

  /// No description provided for @msgDistrictLost.
  ///
  /// In en, this message translates to:
  /// **'You lost your hold on {district}'**
  String msgDistrictLost(String district);

  /// No description provided for @msgTribute.
  ///
  /// In en, this message translates to:
  /// **'Your districts paid {amount} CZK'**
  String msgTribute(String amount);

  /// No description provided for @districtsToggle.
  ///
  /// In en, this message translates to:
  /// **'Districts'**
  String get districtsToggle;

  /// Pause menu: the district the player is in and their influence there.
  ///
  /// In en, this message translates to:
  /// **'{district} · influence {percent} %'**
  String districtInfluence(String district, String percent);

  /// No description provided for @districtOwned.
  ///
  /// In en, this message translates to:
  /// **'yours'**
  String get districtOwned;

  /// No description provided for @roleBase.
  ///
  /// In en, this message translates to:
  /// **'Base'**
  String get roleBase;

  /// No description provided for @siteBase0.
  ///
  /// In en, this message translates to:
  /// **'Linden Garages'**
  String get siteBase0;

  /// No description provided for @siteBase1.
  ///
  /// In en, this message translates to:
  /// **'Old Soda Works'**
  String get siteBase1;

  /// No description provided for @siteBase2.
  ///
  /// In en, this message translates to:
  /// **'Sunny Side Workshops'**
  String get siteBase2;

  /// No description provided for @siteBase3.
  ///
  /// In en, this message translates to:
  /// **'Chestnut Yard'**
  String get siteBase3;

  /// No description provided for @itemBuyBase.
  ///
  /// In en, this message translates to:
  /// **'Buy it as your base'**
  String get itemBuyBase;

  /// No description provided for @itemStash.
  ///
  /// In en, this message translates to:
  /// **'Leave your ammunition in the store'**
  String get itemStash;

  /// No description provided for @itemUnstash.
  ///
  /// In en, this message translates to:
  /// **'Take ammunition from the store ({count})'**
  String itemUnstash(String count);

  /// No description provided for @itemPark.
  ///
  /// In en, this message translates to:
  /// **'Park the vehicle in the garage'**
  String get itemPark;

  /// No description provided for @itemFetch.
  ///
  /// In en, this message translates to:
  /// **'Take out: {vehicle}'**
  String itemFetch(String vehicle);

  /// No description provided for @itemBuildTurret.
  ///
  /// In en, this message translates to:
  /// **'Machine-gun nest on the roof'**
  String get itemBuildTurret;

  /// No description provided for @itemBuildMedic.
  ///
  /// In en, this message translates to:
  /// **'Medic at the door'**
  String get itemBuildMedic;

  /// No description provided for @itemBuildGarage.
  ///
  /// In en, this message translates to:
  /// **'Third garage stall'**
  String get itemBuildGarage;

  /// No description provided for @itemGuard.
  ///
  /// In en, this message translates to:
  /// **'{name}: guard the base'**
  String itemGuard(String name);

  /// No description provided for @itemRecall.
  ///
  /// In en, this message translates to:
  /// **'{name}: back to the crew'**
  String itemRecall(String name);

  /// No description provided for @baseOther.
  ///
  /// In en, this message translates to:
  /// **'Your base is elsewhere.'**
  String get baseOther;

  /// No description provided for @baseInfo.
  ///
  /// In en, this message translates to:
  /// **'Garage {used}/{stalls} · store {ammo} rounds'**
  String baseInfo(String used, String stalls, String ammo);

  /// No description provided for @msgDone.
  ///
  /// In en, this message translates to:
  /// **'Done'**
  String get msgDone;

  /// The rival gang, fictional.
  ///
  /// In en, this message translates to:
  /// **'Violet Hand'**
  String get gangName;

  /// No description provided for @msgRaidOnBase.
  ///
  /// In en, this message translates to:
  /// **'{gang} are coming for your base! A minute to get there.'**
  String msgRaidOnBase(String gang);

  /// No description provided for @msgRaidOnDistrict.
  ///
  /// In en, this message translates to:
  /// **'{gang} are coming for {district}! A minute to get there.'**
  String msgRaidOnDistrict(String gang, String district);

  /// No description provided for @msgRaidStart.
  ///
  /// In en, this message translates to:
  /// **'The raid is on!'**
  String get msgRaidStart;

  /// No description provided for @msgRaidRepelled.
  ///
  /// In en, this message translates to:
  /// **'Raid beaten off. {amount} CZK.'**
  String msgRaidRepelled(String amount);

  /// No description provided for @msgRaidLostBase.
  ///
  /// In en, this message translates to:
  /// **'The gang plundered your base store.'**
  String get msgRaidLostBase;

  /// No description provided for @msgRaidLostDistrict.
  ///
  /// In en, this message translates to:
  /// **'The gang took a hold on {district}.'**
  String msgRaidLostDistrict(String district);

  /// No description provided for @msgGangBeaten.
  ///
  /// In en, this message translates to:
  /// **'The {gang} seat has fallen! {amount} CZK.'**
  String msgGangBeaten(String gang, String amount);

  /// No description provided for @itemBuildWall.
  ///
  /// In en, this message translates to:
  /// **'Wall and gate'**
  String get itemBuildWall;

  /// No description provided for @mapGangSeat.
  ///
  /// In en, this message translates to:
  /// **'Seat of the {gang}'**
  String mapGangSeat(String gang);

  /// No description provided for @jobClear.
  ///
  /// In en, this message translates to:
  /// **'Drive the gang out'**
  String get jobClear;

  /// No description provided for @objClear.
  ///
  /// In en, this message translates to:
  /// **'Clear the gang out of the marked corner'**
  String get objClear;

  /// Debug panel: raw controller state.
  ///
  /// In en, this message translates to:
  /// **'Pad: {state}'**
  String debugPad(String state);

  /// Touch button in a car: hold for the handbrake (slide).
  ///
  /// In en, this message translates to:
  /// **'Handbrake'**
  String get btnHandbrake;

  /// Message when a game controller connects; ≡ and ⋯ are the Menu and Options buttons.
  ///
  /// In en, this message translates to:
  /// **'Controller connected · ≡ pause · ⋯ map'**
  String get padConnected;

  /// Message when the game controller disconnects.
  ///
  /// In en, this message translates to:
  /// **'Controller disconnected, game paused'**
  String get padDisconnected;

  /// Settings, controller mapping table.
  ///
  /// In en, this message translates to:
  /// **'Controller'**
  String get padTitle;

  /// Settings, controller mapping table.
  ///
  /// In en, this message translates to:
  /// **'With a controller connected (Backbone, Xbox, DualSense).'**
  String get padHint;

  /// Settings, controller mapping table.
  ///
  /// In en, this message translates to:
  /// **'Invert aim Y axis'**
  String get padInvertAim;

  /// Settings, controller mapping table.
  ///
  /// In en, this message translates to:
  /// **'Control'**
  String get padColControl;

  /// Settings, controller mapping table.
  ///
  /// In en, this message translates to:
  /// **'On foot'**
  String get padColFoot;

  /// Settings, controller mapping table.
  ///
  /// In en, this message translates to:
  /// **'In a car'**
  String get padColCar;

  /// Settings, controller mapping table.
  ///
  /// In en, this message translates to:
  /// **'Left stick'**
  String get padLeftStick;

  /// Settings, controller mapping table.
  ///
  /// In en, this message translates to:
  /// **'Right stick'**
  String get padRightStick;

  /// Settings, controller mapping table.
  ///
  /// In en, this message translates to:
  /// **'D-pad'**
  String get padDpad;

  /// Settings, controller mapping table.
  ///
  /// In en, this message translates to:
  /// **'walk'**
  String get padWalk;

  /// Settings, controller mapping table.
  ///
  /// In en, this message translates to:
  /// **'steer, ↓ handbrake'**
  String get padSteer;

  /// Settings, controller mapping table.
  ///
  /// In en, this message translates to:
  /// **'aim (snaps to a hostile)'**
  String get padAim;

  /// Settings, controller mapping table.
  ///
  /// In en, this message translates to:
  /// **'look around'**
  String get padLook;

  /// Settings, controller mapping table.
  ///
  /// In en, this message translates to:
  /// **'throttle'**
  String get padThrottle;

  /// Settings, controller mapping table.
  ///
  /// In en, this message translates to:
  /// **'brake, reverse'**
  String get padBrake;

  /// Settings, controller mapping table.
  ///
  /// In en, this message translates to:
  /// **'← → weapon, ↑ map, ↓ Info'**
  String get padPrevNext;

  /// Settings, controller mapping table.
  ///
  /// In en, this message translates to:
  /// **'↑ map, ↓ Info'**
  String get padMapInfo;

  /// Settings, controller mapping table.
  ///
  /// In en, this message translates to:
  /// **'next weapon'**
  String get padNextWeapon;

  /// Settings, controller mapping table.
  ///
  /// In en, this message translates to:
  /// **'Fire (machine gun)'**
  String get padCarGun;

  /// Settings, controller mapping table.
  ///
  /// In en, this message translates to:
  /// **'drop / call the crew'**
  String get padCrew;

  /// Settings, controller mapping table.
  ///
  /// In en, this message translates to:
  /// **'pause'**
  String get padPause;

  /// Settings, controller mapping table.
  ///
  /// In en, this message translates to:
  /// **'–'**
  String get padNone;

  /// No description provided for @figureLabTitle.
  ///
  /// In en, this message translates to:
  /// **'Figure lab'**
  String get figureLabTitle;

  /// No description provided for @figureLabHint.
  ///
  /// In en, this message translates to:
  /// **'Every move of the figure, slow motion, looks and weapons (tuning)'**
  String get figureLabHint;

  /// No description provided for @figureLabSlow.
  ///
  /// In en, this message translates to:
  /// **'Slow'**
  String get figureLabSlow;

  /// No description provided for @figureLabLook.
  ///
  /// In en, this message translates to:
  /// **'Another look'**
  String get figureLabLook;

  /// No description provided for @figureLabWeapon.
  ///
  /// In en, this message translates to:
  /// **'Weapon'**
  String get figureLabWeapon;

  /// No description provided for @padSprint.
  ///
  /// In en, this message translates to:
  /// **'sprint'**
  String get padSprint;

  /// No description provided for @padLock.
  ///
  /// In en, this message translates to:
  /// **'lock onto a foe'**
  String get padLock;

  /// Settings switch: rotate the game to landscape while a controller is connected.
  ///
  /// In en, this message translates to:
  /// **'Landscape with a controller'**
  String get padRotate;

  /// Settings: live raw controller state.
  ///
  /// In en, this message translates to:
  /// **'State: {state}'**
  String padState(String state);

  /// Settings: no controller connected.
  ///
  /// In en, this message translates to:
  /// **'no controller'**
  String get padNoneConnected;

  /// Settings: keyboard and mouse section title.
  ///
  /// In en, this message translates to:
  /// **'Keyboard and mouse'**
  String get kbTitle;

  /// Keyboard table: WASD at the wheel.
  ///
  /// In en, this message translates to:
  /// **'throttle, brake, steering'**
  String get kbDrive;

  /// Keyboard table: the mouse.
  ///
  /// In en, this message translates to:
  /// **'Mouse'**
  String get kbMouse;

  /// Keyboard table: left mouse button.
  ///
  /// In en, this message translates to:
  /// **'Left button'**
  String get kbLeftButton;

  /// Keyboard table: mouse wheel and the Q / C keys (next / previous weapon).
  ///
  /// In en, this message translates to:
  /// **'Wheel, Q / C, 1–6'**
  String get kbWheel;

  /// Keys table: the keys of the camera zoom
  ///
  /// In en, this message translates to:
  /// **'Ctrl + wheel, Page Up / Down, + / −'**
  String get kbZoomKeys;

  /// Controls table: the camera zoom
  ///
  /// In en, this message translates to:
  /// **'camera zoom'**
  String get padZoom;

  /// Keyboard table: the space bar.
  ///
  /// In en, this message translates to:
  /// **'Space'**
  String get kbSpace;

  /// Keyboard table: the I key shows place names.
  ///
  /// In en, this message translates to:
  /// **'place names'**
  String get kbInfo;

  /// Settings: fullscreen window (desktop).
  ///
  /// In en, this message translates to:
  /// **'Fullscreen'**
  String get fullscreenToggle;

  /// Settings: keys that toggle fullscreen.
  ///
  /// In en, this message translates to:
  /// **'F11 or Alt+Enter'**
  String get fullscreenHint;

  /// No description provided for @quipCarjack1.
  ///
  /// In en, this message translates to:
  /// **'I\'ll borrow this. I\'ll bring it back. Probably.'**
  String get quipCarjack1;

  /// No description provided for @quipCarjack2.
  ///
  /// In en, this message translates to:
  /// **'Relax, it\'s just a test drive.'**
  String get quipCarjack2;

  /// No description provided for @quipCarjack3.
  ///
  /// In en, this message translates to:
  /// **'Nice car. Mine now.'**
  String get quipCarjack3;

  /// No description provided for @quipNoAmmo1.
  ///
  /// In en, this message translates to:
  /// **'Click. That\'s not a good sound.'**
  String get quipNoAmmo1;

  /// No description provided for @quipNoAmmo2.
  ///
  /// In en, this message translates to:
  /// **'Out of ammo, still full of confidence.'**
  String get quipNoAmmo2;

  /// No description provided for @quipNoAmmo3.
  ///
  /// In en, this message translates to:
  /// **'Empty. Like my fridge on a Monday.'**
  String get quipNoAmmo3;

  /// No description provided for @quipDied1.
  ///
  /// In en, this message translates to:
  /// **'That one doesn\'t count.'**
  String get quipDied1;

  /// No description provided for @quipDied2.
  ///
  /// In en, this message translates to:
  /// **'Ow. But stylish.'**
  String get quipDied2;

  /// No description provided for @quipDied3.
  ///
  /// In en, this message translates to:
  /// **'Next time, less dying.'**
  String get quipDied3;

  /// No description provided for @quipJobDone1.
  ///
  /// In en, this message translates to:
  /// **'Done. Didn\'t even break a sweat.'**
  String get quipJobDone1;

  /// No description provided for @quipJobDone2.
  ///
  /// In en, this message translates to:
  /// **'Another happy customer.'**
  String get quipJobDone2;

  /// No description provided for @quipJobDone3.
  ///
  /// In en, this message translates to:
  /// **'Professional. Almost.'**
  String get quipJobDone3;

  /// No description provided for @quipJobFailed1.
  ///
  /// In en, this message translates to:
  /// **'That was just practice.'**
  String get quipJobFailed1;

  /// No description provided for @quipJobFailed2.
  ///
  /// In en, this message translates to:
  /// **'Well… at least nobody was watching.'**
  String get quipJobFailed2;

  /// No description provided for @quipJobFailed3.
  ///
  /// In en, this message translates to:
  /// **'Hm. That didn\'t work out.'**
  String get quipJobFailed3;

  /// No description provided for @quipRain1.
  ///
  /// In en, this message translates to:
  /// **'Great. Rain again.'**
  String get quipRain1;

  /// No description provided for @quipRain2.
  ///
  /// In en, this message translates to:
  /// **'Hanspaulka in the rain. Romantic.'**
  String get quipRain2;

  /// No description provided for @quipRain3.
  ///
  /// In en, this message translates to:
  /// **'Who ordered water?'**
  String get quipRain3;

  /// No description provided for @quipSplash1.
  ///
  /// In en, this message translates to:
  /// **'The river is colder than it looks.'**
  String get quipSplash1;

  /// No description provided for @quipSplash2.
  ///
  /// In en, this message translates to:
  /// **'Swimsuit\'s at home, of course.'**
  String get quipSplash2;

  /// No description provided for @quipDistrictWon1.
  ///
  /// In en, this message translates to:
  /// **'This district is ours now.'**
  String get quipDistrictWon1;

  /// No description provided for @quipDistrictWon2.
  ///
  /// In en, this message translates to:
  /// **'New address, same boss.'**
  String get quipDistrictWon2;

  /// No description provided for @quipDistrictLost1.
  ///
  /// In en, this message translates to:
  /// **'We\'ll take that back.'**
  String get quipDistrictLost1;

  /// No description provided for @quipDistrictLost2.
  ///
  /// In en, this message translates to:
  /// **'That hurts more than a bullet.'**
  String get quipDistrictLost2;

  /// No description provided for @quipRaid1.
  ///
  /// In en, this message translates to:
  /// **'Visitors. Unannounced. How lovely.'**
  String get quipRaid1;

  /// No description provided for @quipRaid2.
  ///
  /// In en, this message translates to:
  /// **'Someone\'s coming for our base. Brave.'**
  String get quipRaid2;

  /// No description provided for @quipCrash1.
  ///
  /// In en, this message translates to:
  /// **'That pole wasn\'t there before.'**
  String get quipCrash1;

  /// No description provided for @quipCrash2.
  ///
  /// In en, this message translates to:
  /// **'The insurance will love this.'**
  String get quipCrash2;

  /// No description provided for @quipCrash3.
  ///
  /// In en, this message translates to:
  /// **'Parking sensors would help.'**
  String get quipCrash3;

  /// No description provided for @quipPaid1.
  ///
  /// In en, this message translates to:
  /// **'Money is just paper.'**
  String get quipPaid1;

  /// No description provided for @quipPaid2.
  ///
  /// In en, this message translates to:
  /// **'Mum wouldn\'t approve.'**
  String get quipPaid2;

  /// No description provided for @quipPaid3.
  ///
  /// In en, this message translates to:
  /// **'Retail therapy.'**
  String get quipPaid3;

  /// No description provided for @quipTram1.
  ///
  /// In en, this message translates to:
  /// **'The tram always has right of way. Sadly.'**
  String get quipTram1;

  /// No description provided for @quipTram2.
  ///
  /// In en, this message translates to:
  /// **'Tram\'s ringing. I\'m moving.'**
  String get quipTram2;

  /// No description provided for @quipIdle1.
  ///
  /// In en, this message translates to:
  /// **'So, are we just going to stand here?'**
  String get quipIdle1;

  /// No description provided for @quipIdle2.
  ///
  /// In en, this message translates to:
  /// **'Hanspaulka won\'t rob itself.'**
  String get quipIdle2;

  /// No description provided for @quipIdle3.
  ///
  /// In en, this message translates to:
  /// **'Boring. Lovely, quiet boring.'**
  String get quipIdle3;

  /// No description provided for @radioHost11.
  ///
  /// In en, this message translates to:
  /// **'You\'re listening to Hanspaulka FM. Funk nobody can steal.'**
  String get radioHost11;

  /// No description provided for @radioHost12.
  ///
  /// In en, this message translates to:
  /// **'Hanspaulka FM. We play even when nobody\'s listening.'**
  String get radioHost12;

  /// No description provided for @radioHost21.
  ///
  /// In en, this message translates to:
  /// **'Podbaba Rock. Loud, because the neighbours don\'t sleep anyway.'**
  String get radioHost21;

  /// No description provided for @radioHost22.
  ///
  /// In en, this message translates to:
  /// **'This is Podbaba Rock. Guitars, concrete and the river.'**
  String get radioHost22;

  /// No description provided for @radioHost31.
  ///
  /// In en, this message translates to:
  /// **'Baba Lounge. Jazz for slow rides.'**
  String get radioHost31;

  /// No description provided for @radioHost32.
  ///
  /// In en, this message translates to:
  /// **'Baba Lounge. Slow down. Or at least pretend to.'**
  String get radioHost32;

  /// No description provided for @radioStation1.
  ///
  /// In en, this message translates to:
  /// **'Hanspaulka FM'**
  String get radioStation1;

  /// No description provided for @radioStation2.
  ///
  /// In en, this message translates to:
  /// **'Podbaba Rock'**
  String get radioStation2;

  /// No description provided for @radioStation3.
  ///
  /// In en, this message translates to:
  /// **'Baba Lounge'**
  String get radioStation3;

  /// No description provided for @radioOff.
  ///
  /// In en, this message translates to:
  /// **'Radio off'**
  String get radioOff;

  /// No description provided for @btnHorn.
  ///
  /// In en, this message translates to:
  /// **'Horn'**
  String get btnHorn;

  /// No description provided for @btnRadio.
  ///
  /// In en, this message translates to:
  /// **'Radio'**
  String get btnRadio;

  /// No description provided for @soundEffectsVolume.
  ///
  /// In en, this message translates to:
  /// **'Effects'**
  String get soundEffectsVolume;

  /// No description provided for @soundVoiceVolume.
  ///
  /// In en, this message translates to:
  /// **'Voices'**
  String get soundVoiceVolume;

  /// No description provided for @soundMusicVolume.
  ///
  /// In en, this message translates to:
  /// **'Music and radio'**
  String get soundMusicVolume;

  /// No description provided for @subtitlesToggle.
  ///
  /// In en, this message translates to:
  /// **'Quip subtitles'**
  String get subtitlesToggle;

  /// No description provided for @subtitlesHint.
  ///
  /// In en, this message translates to:
  /// **'What the character says also shows as text.'**
  String get subtitlesHint;

  /// No description provided for @msgLowFuel.
  ///
  /// In en, this message translates to:
  /// **'Running out of fuel, the arrow points to a pump'**
  String get msgLowFuel;

  /// No description provided for @msgJerrycan.
  ///
  /// In en, this message translates to:
  /// **'Topped up from the jerrycan'**
  String get msgJerrycan;

  /// No description provided for @itemJerrycan.
  ///
  /// In en, this message translates to:
  /// **'Jerrycan of fuel'**
  String get itemJerrycan;

  /// No description provided for @speedUnit.
  ///
  /// In en, this message translates to:
  /// **'km/h'**
  String get speedUnit;

  /// No description provided for @weaponBarHint.
  ///
  /// In en, this message translates to:
  /// **'Tap a weapon, or press 1–6 (1 = fists)'**
  String get weaponBarHint;

  /// No description provided for @tipsTitle.
  ///
  /// In en, this message translates to:
  /// **'Tips'**
  String get tipsTitle;

  /// No description provided for @tipOffroad.
  ///
  /// In en, this message translates to:
  /// **'Off the road and pavement a car is slower and gets dirty.'**
  String get tipOffroad;

  /// No description provided for @tipJerrycan.
  ///
  /// In en, this message translates to:
  /// **'A jerrycan from the pump is poured in by itself when you get into a car with less than half a tank.'**
  String get tipJerrycan;

  /// No description provided for @tipSpeed.
  ///
  /// In en, this message translates to:
  /// **'The speedometer turns red above the street\'s speed limit.'**
  String get tipSpeed;

  /// No description provided for @vehPolice.
  ///
  /// In en, this message translates to:
  /// **'Police car'**
  String get vehPolice;

  /// No description provided for @rolePolice.
  ///
  /// In en, this message translates to:
  /// **'Police station'**
  String get rolePolice;

  /// No description provided for @sitePolice0.
  ///
  /// In en, this message translates to:
  /// **'Dejvice Police Station'**
  String get sitePolice0;

  /// No description provided for @sitePolice1.
  ///
  /// In en, this message translates to:
  /// **'City Police'**
  String get sitePolice1;

  /// No description provided for @sitePolice2.
  ///
  /// In en, this message translates to:
  /// **'Hanspaulka Precinct'**
  String get sitePolice2;

  /// No description provided for @sitePolice3.
  ///
  /// In en, this message translates to:
  /// **'Podbaba Precinct'**
  String get sitePolice3;

  /// No description provided for @itemNewPlates.
  ///
  /// In en, this message translates to:
  /// **'New number plates'**
  String get itemNewPlates;

  /// No description provided for @itemPayFine.
  ///
  /// In en, this message translates to:
  /// **'Pay the fine'**
  String get itemPayFine;

  /// No description provided for @jobAmends.
  ///
  /// In en, this message translates to:
  /// **'Amends'**
  String get jobAmends;

  /// No description provided for @objAmendsGet.
  ///
  /// In en, this message translates to:
  /// **'Pick up the gift for the district'**
  String get objAmendsGet;

  /// No description provided for @objAmendsDrop.
  ///
  /// In en, this message translates to:
  /// **'Deliver the gift so the district forgives you'**
  String get objAmendsDrop;

  /// No description provided for @msgWantedUp.
  ///
  /// In en, this message translates to:
  /// **'Wanted level {level}'**
  String msgWantedUp(String level);

  /// No description provided for @msgWantedDown.
  ///
  /// In en, this message translates to:
  /// **'The police is losing you, wanted level {level}'**
  String msgWantedDown(String level);

  /// No description provided for @msgWantedGone.
  ///
  /// In en, this message translates to:
  /// **'The police has lost you'**
  String get msgWantedGone;

  /// No description provided for @msgArrested.
  ///
  /// In en, this message translates to:
  /// **'Caught!'**
  String get msgArrested;

  /// No description provided for @msgSurrendered.
  ///
  /// In en, this message translates to:
  /// **'Fine of {amount} CZK paid'**
  String msgSurrendered(String amount);

  /// No description provided for @msgBribed.
  ///
  /// In en, this message translates to:
  /// **'They took the {amount} CZK bribe, you are clean'**
  String msgBribed(String amount);

  /// No description provided for @msgBribeFailed.
  ///
  /// In en, this message translates to:
  /// **'They refused the bribe! Wanted level up'**
  String get msgBribeFailed;

  /// No description provided for @msgFled.
  ///
  /// In en, this message translates to:
  /// **'You run! Wanted level up'**
  String get msgFled;

  /// No description provided for @msgSpeedFine.
  ///
  /// In en, this message translates to:
  /// **'Speeding fine {amount} CZK'**
  String msgSpeedFine(String amount);

  /// No description provided for @msgCompensation.
  ///
  /// In en, this message translates to:
  /// **'Compensation to the family {amount} CZK'**
  String msgCompensation(String amount);

  /// No description provided for @msgDistrictHated.
  ///
  /// In en, this message translates to:
  /// **'{district} hates you'**
  String msgDistrictHated(String district);

  /// No description provided for @msgMegaphoneCar.
  ///
  /// In en, this message translates to:
  /// **'Police! Stop the vehicle!'**
  String get msgMegaphoneCar;

  /// No description provided for @msgMegaphoneFoot.
  ///
  /// In en, this message translates to:
  /// **'Police! Stop, hands up!'**
  String get msgMegaphoneFoot;

  /// No description provided for @msgWantedCleared.
  ///
  /// In en, this message translates to:
  /// **'The police is not after you'**
  String get msgWantedCleared;

  /// No description provided for @wantedLabel.
  ///
  /// In en, this message translates to:
  /// **'Wanted level {level} of 5'**
  String wantedLabel(String level);

  /// No description provided for @arrestTitle.
  ///
  /// In en, this message translates to:
  /// **'Caught'**
  String get arrestTitle;

  /// No description provided for @arrestBody.
  ///
  /// In en, this message translates to:
  /// **'The police has you. Wanted level {level}.'**
  String arrestBody(String level);

  /// No description provided for @arrestSurrender.
  ///
  /// In en, this message translates to:
  /// **'Give up: {amount} CZK fine'**
  String arrestSurrender(String amount);

  /// No description provided for @arrestSurrenderAmmo.
  ///
  /// In en, this message translates to:
  /// **'Give up: {amount} CZK fine, ammunition taken'**
  String arrestSurrenderAmmo(String amount);

  /// No description provided for @arrestBribe.
  ///
  /// In en, this message translates to:
  /// **'Bribe: {amount} CZK'**
  String arrestBribe(String amount);

  /// No description provided for @arrestBribeShort.
  ///
  /// In en, this message translates to:
  /// **'You lack the {amount} CZK for a bribe'**
  String arrestBribeShort(String amount);

  /// No description provided for @arrestFlee.
  ///
  /// In en, this message translates to:
  /// **'Run'**
  String get arrestFlee;

  /// No description provided for @arrestHint.
  ///
  /// In en, this message translates to:
  /// **'A bribe may fail, running raises the wanted level.'**
  String get arrestHint;

  /// No description provided for @posterWanted.
  ///
  /// In en, this message translates to:
  /// **'WANTED'**
  String get posterWanted;

  /// No description provided for @tipPolice.
  ///
  /// In en, this message translates to:
  /// **'The police only learns what somebody saw or heard. Out of its sight the wanted level drops; the workshop clears it with a new colour or new plates.'**
  String get tipPolice;

  /// No description provided for @tipHated.
  ///
  /// In en, this message translates to:
  /// **'A district where you kill people starts to hate you. Only an Amends job from a dispatch makes it right.'**
  String get tipHated;

  /// No description provided for @tipMelee.
  ///
  /// In en, this message translates to:
  /// **'Fists are in the first slot: left, right, kick. With a gun in hand you hit with the butt up close. A blow from behind on someone who does not know about you takes them down quietly.'**
  String get tipMelee;

  /// No description provided for @tipRoll.
  ///
  /// In en, this message translates to:
  /// **'Roll: for a moment nothing hits you. At a fence or a boat the button jumps. Sprint: the stick to its edge, Ctrl, or L3 on a controller; L2 locks onto a foe.'**
  String get tipRoll;

  /// No description provided for @wardrobeTitle.
  ///
  /// In en, this message translates to:
  /// **'Wardrobe'**
  String get wardrobeTitle;

  /// No description provided for @wardrobeTabLook.
  ///
  /// In en, this message translates to:
  /// **'Look'**
  String get wardrobeTabLook;

  /// No description provided for @wardrobeTabGang.
  ///
  /// In en, this message translates to:
  /// **'Gang'**
  String get wardrobeTabGang;

  /// No description provided for @wardrobeTabCrew.
  ///
  /// In en, this message translates to:
  /// **'Crew'**
  String get wardrobeTabCrew;

  /// No description provided for @wardrobeStart.
  ///
  /// In en, this message translates to:
  /// **'Hit the streets'**
  String get wardrobeStart;

  /// No description provided for @wardrobeDone.
  ///
  /// In en, this message translates to:
  /// **'Done'**
  String get wardrobeDone;

  /// No description provided for @wardrobeShuffle.
  ///
  /// In en, this message translates to:
  /// **'Shuffle'**
  String get wardrobeShuffle;

  /// No description provided for @wardrobeGangName.
  ///
  /// In en, this message translates to:
  /// **'Gang name'**
  String get wardrobeGangName;

  /// No description provided for @wardrobeGangDefault.
  ///
  /// In en, this message translates to:
  /// **'Hanspaulka Boys'**
  String get wardrobeGangDefault;

  /// No description provided for @wardrobeColourA.
  ///
  /// In en, this message translates to:
  /// **'Main colour'**
  String get wardrobeColourA;

  /// No description provided for @wardrobeColourB.
  ///
  /// In en, this message translates to:
  /// **'Second colour'**
  String get wardrobeColourB;

  /// No description provided for @wardrobeEmblem.
  ///
  /// In en, this message translates to:
  /// **'Emblem'**
  String get wardrobeEmblem;

  /// No description provided for @wardrobeCrewEmpty.
  ///
  /// In en, this message translates to:
  /// **'No crew yet. Hire them at the bar.'**
  String get wardrobeCrewEmpty;

  /// No description provided for @wardrobeCrewHint.
  ///
  /// In en, this message translates to:
  /// **'The crew wears the gang\'s colours.'**
  String get wardrobeCrewHint;

  /// No description provided for @itemWardrobe.
  ///
  /// In en, this message translates to:
  /// **'Wardrobe'**
  String get itemWardrobe;

  /// No description provided for @itemDressCrew.
  ///
  /// In en, this message translates to:
  /// **'Dress the crew'**
  String get itemDressCrew;

  /// No description provided for @lookGender.
  ///
  /// In en, this message translates to:
  /// **'Gender'**
  String get lookGender;

  /// Comma-separated labels, in the order of lookAttributes in lib/core/look/attributes.dart.
  ///
  /// In en, this message translates to:
  /// **'Man,Woman,Androgynous'**
  String get lookGenderOptions;

  /// No description provided for @lookEthnicity.
  ///
  /// In en, this message translates to:
  /// **'Origin'**
  String get lookEthnicity;

  /// Comma-separated labels, in the order of lookAttributes in lib/core/look/attributes.dart.
  ///
  /// In en, this message translates to:
  /// **'Mediterranean,Nordic,Latin American,Middle Eastern,South Asian,East Asian,Southeast Asian,African'**
  String get lookEthnicityOptions;

  /// No description provided for @lookBuild.
  ///
  /// In en, this message translates to:
  /// **'Build'**
  String get lookBuild;

  /// Comma-separated labels, in the order of lookAttributes in lib/core/look/attributes.dart.
  ///
  /// In en, this message translates to:
  /// **'Average,Slim,Athletic,Muscular,Plus size'**
  String get lookBuildOptions;

  /// No description provided for @lookHeight.
  ///
  /// In en, this message translates to:
  /// **'Height'**
  String get lookHeight;

  /// Comma-separated labels, in the order of lookAttributes in lib/core/look/attributes.dart.
  ///
  /// In en, this message translates to:
  /// **'Average,Petite,Tall'**
  String get lookHeightOptions;

  /// No description provided for @lookHairStyle.
  ///
  /// In en, this message translates to:
  /// **'Hair'**
  String get lookHairStyle;

  /// Comma-separated labels, in the order of lookAttributes in lib/core/look/attributes.dart.
  ///
  /// In en, this message translates to:
  /// **'Short,Buzz,Bald,Undercut,Mohawk,Bob,Long straight,Curly,Afro,Dreadlocks,Ponytail,Bun'**
  String get lookHairStyleOptions;

  /// No description provided for @lookHairColor.
  ///
  /// In en, this message translates to:
  /// **'Hair colour'**
  String get lookHairColor;

  /// Comma-separated labels, in the order of lookAttributes in lib/core/look/attributes.dart.
  ///
  /// In en, this message translates to:
  /// **'Dark brown,Black,Brown,Blonde,Platinum,Red,Grey,White,Blue,Pink,Green'**
  String get lookHairColorOptions;

  /// No description provided for @lookBeard.
  ///
  /// In en, this message translates to:
  /// **'Beard'**
  String get lookBeard;

  /// Comma-separated labels, in the order of lookAttributes in lib/core/look/attributes.dart.
  ///
  /// In en, this message translates to:
  /// **'Shaved,Stubble,Short,Full beard,Goatee,Moustache'**
  String get lookBeardOptions;

  /// No description provided for @lookOutfit.
  ///
  /// In en, this message translates to:
  /// **'Outfit'**
  String get lookOutfit;

  /// Comma-separated labels, in the order of lookAttributes in lib/core/look/attributes.dart.
  ///
  /// In en, this message translates to:
  /// **'Streetwear,Casual,Shirt and jeans,Tank top,Leather,Suit,Knitwear,Sportswear,Punk,Gangsta'**
  String get lookOutfitOptions;

  /// No description provided for @lookOutfitColor.
  ///
  /// In en, this message translates to:
  /// **'Outfit colour'**
  String get lookOutfitColor;

  /// Comma-separated labels, in the order of lookAttributes in lib/core/look/attributes.dart.
  ///
  /// In en, this message translates to:
  /// **'Grey,Black,White,Red,Blue,Green,Pink,Purple,Gold,Beige'**
  String get lookOutfitColorOptions;

  /// No description provided for @lookHeadwear.
  ///
  /// In en, this message translates to:
  /// **'Headwear'**
  String get lookHeadwear;

  /// Comma-separated labels, in the order of lookAttributes in lib/core/look/attributes.dart.
  ///
  /// In en, this message translates to:
  /// **'None,Cap,Beanie,Hat,Beret,Headscarf'**
  String get lookHeadwearOptions;

  /// No description provided for @lookGlasses.
  ///
  /// In en, this message translates to:
  /// **'Glasses'**
  String get lookGlasses;

  /// Comma-separated labels, in the order of lookAttributes in lib/core/look/attributes.dart.
  ///
  /// In en, this message translates to:
  /// **'None,Glasses,Round,Sunglasses'**
  String get lookGlassesOptions;

  /// No description provided for @btnReload.
  ///
  /// In en, this message translates to:
  /// **'Reload'**
  String get btnReload;

  /// No description provided for @itemMagazine.
  ///
  /// In en, this message translates to:
  /// **'Bigger magazine: {weapon} → {tier}'**
  String itemMagazine(String weapon, String tier);

  /// No description provided for @itemFastReload.
  ///
  /// In en, this message translates to:
  /// **'Faster reload: {weapon} → {tier}'**
  String itemFastReload(String weapon, String tier);

  /// HUD weapon line while the magazine reloads.
  ///
  /// In en, this message translates to:
  /// **'reloading'**
  String get hudReloading;

  /// No description provided for @tipReload.
  ///
  /// In en, this message translates to:
  /// **'An empty magazine reloads by itself. To reload sooner: R, X on a controller, or tap the weapon in the bar.'**
  String get tipReload;

  /// No description provided for @vehRattler.
  ///
  /// In en, this message translates to:
  /// **'Banger'**
  String get vehRattler;

  /// No description provided for @vehSports.
  ///
  /// In en, this message translates to:
  /// **'Sports car'**
  String get vehSports;

  /// No description provided for @msgStall.
  ///
  /// In en, this message translates to:
  /// **'The engine died'**
  String get msgStall;

  /// No description provided for @shoutSpot1.
  ///
  /// In en, this message translates to:
  /// **'Hey, you!'**
  String get shoutSpot1;

  /// No description provided for @shoutSpot2.
  ///
  /// In en, this message translates to:
  /// **'Over there!'**
  String get shoutSpot2;

  /// No description provided for @shoutSpot3.
  ///
  /// In en, this message translates to:
  /// **'What are you looking at?'**
  String get shoutSpot3;

  /// No description provided for @shoutSpotAngry1.
  ///
  /// In en, this message translates to:
  /// **'Now we\'ve got you!'**
  String get shoutSpotAngry1;

  /// No description provided for @shoutSpotAngry2.
  ///
  /// In en, this message translates to:
  /// **'No way out now!'**
  String get shoutSpotAngry2;

  /// No description provided for @shoutSpotAngry3.
  ///
  /// In en, this message translates to:
  /// **'You again?'**
  String get shoutSpotAngry3;

  /// No description provided for @shoutFire1.
  ///
  /// In en, this message translates to:
  /// **'Fire!'**
  String get shoutFire1;

  /// No description provided for @shoutFire2.
  ///
  /// In en, this message translates to:
  /// **'Shoot!'**
  String get shoutFire2;

  /// No description provided for @shoutFire3.
  ///
  /// In en, this message translates to:
  /// **'Cover me!'**
  String get shoutFire3;

  /// No description provided for @shoutFireAngry1.
  ///
  /// In en, this message translates to:
  /// **'Light it up!'**
  String get shoutFireAngry1;

  /// No description provided for @shoutFireAngry2.
  ///
  /// In en, this message translates to:
  /// **'Take them down!'**
  String get shoutFireAngry2;

  /// No description provided for @shoutFireAngry3.
  ///
  /// In en, this message translates to:
  /// **'No mercy!'**
  String get shoutFireAngry3;

  /// No description provided for @shoutFlee1.
  ///
  /// In en, this message translates to:
  /// **'Fall back!'**
  String get shoutFlee1;

  /// No description provided for @shoutFlee2.
  ///
  /// In en, this message translates to:
  /// **'We\'re out of here!'**
  String get shoutFlee2;

  /// No description provided for @shoutFlee3.
  ///
  /// In en, this message translates to:
  /// **'Not worth it!'**
  String get shoutFlee3;

  /// No description provided for @wardrobeFace.
  ///
  /// In en, this message translates to:
  /// **'Face'**
  String get wardrobeFace;

  /// No description provided for @wardrobeImport.
  ///
  /// In en, this message translates to:
  /// **'Import from Avatar'**
  String get wardrobeImport;

  /// No description provided for @wardrobeImportBad.
  ///
  /// In en, this message translates to:
  /// **'That is not an Avatar character pack (.rajon).'**
  String get wardrobeImportBad;

  /// No description provided for @wardrobeImported.
  ///
  /// In en, this message translates to:
  /// **'{name} is in the wardrobe.'**
  String wardrobeImported(String name);

  /// No description provided for @wardrobeOwnFace.
  ///
  /// In en, this message translates to:
  /// **'Own'**
  String get wardrobeOwnFace;

  /// No description provided for @wardrobeNoFace.
  ///
  /// In en, this message translates to:
  /// **'No face'**
  String get wardrobeNoFace;

  /// No description provided for @msgPlayerJoined.
  ///
  /// In en, this message translates to:
  /// **'Player 2 is in.'**
  String get msgPlayerJoined;

  /// No description provided for @msgPlayerLeft.
  ///
  /// In en, this message translates to:
  /// **'Player 2 left.'**
  String get msgPlayerLeft;

  /// No description provided for @msgRegrouped.
  ///
  /// In en, this message translates to:
  /// **'Player 2 got too far and is back beside you.'**
  String get msgRegrouped;

  /// No description provided for @msgPassenger.
  ///
  /// In en, this message translates to:
  /// **'Riding together: the passenger can shoot.'**
  String get msgPassenger;

  /// No description provided for @hudPlayer.
  ///
  /// In en, this message translates to:
  /// **'Player {n}'**
  String hudPlayer(String n);

  /// No description provided for @pauseJoin.
  ///
  /// In en, this message translates to:
  /// **'Add player 2'**
  String get pauseJoin;

  /// No description provided for @pauseJoinHint.
  ///
  /// In en, this message translates to:
  /// **'Plays on a controller; a second controller also joins with ≡.'**
  String get pauseJoinHint;

  /// No description provided for @pauseLeave.
  ///
  /// In en, this message translates to:
  /// **'Remove player 2'**
  String get pauseLeave;

  /// No description provided for @joinNoPad.
  ///
  /// In en, this message translates to:
  /// **'Connect a controller for player 2.'**
  String get joinNoPad;

  /// No description provided for @netTitle.
  ///
  /// In en, this message translates to:
  /// **'Play over the network'**
  String get netTitle;

  /// No description provided for @netIntro.
  ///
  /// In en, this message translates to:
  /// **'2–8 players in one Hanspaulka, everyone on their own device. One opens a room, the others enter its code.'**
  String get netIntro;

  /// No description provided for @netName.
  ///
  /// In en, this message translates to:
  /// **'Your name'**
  String get netName;

  /// No description provided for @netCreate.
  ///
  /// In en, this message translates to:
  /// **'Open a room'**
  String get netCreate;

  /// No description provided for @netCode.
  ///
  /// In en, this message translates to:
  /// **'Room code'**
  String get netCode;

  /// No description provided for @netJoin.
  ///
  /// In en, this message translates to:
  /// **'Join'**
  String get netJoin;

  /// No description provided for @netCopy.
  ///
  /// In en, this message translates to:
  /// **'Copy the code'**
  String get netCopy;

  /// No description provided for @netShare.
  ///
  /// In en, this message translates to:
  /// **'Send the code to your friends.'**
  String get netShare;

  /// No description provided for @netHost.
  ///
  /// In en, this message translates to:
  /// **'Host'**
  String get netHost;

  /// No description provided for @netYou.
  ///
  /// In en, this message translates to:
  /// **'you'**
  String get netYou;

  /// No description provided for @netStart.
  ///
  /// In en, this message translates to:
  /// **'Start'**
  String get netStart;

  /// No description provided for @netNeedMore.
  ///
  /// In en, this message translates to:
  /// **'Waiting for another player'**
  String get netNeedMore;

  /// No description provided for @netWaitHost.
  ///
  /// In en, this message translates to:
  /// **'Waiting for the host to start.'**
  String get netWaitHost;

  /// No description provided for @netLeave.
  ///
  /// In en, this message translates to:
  /// **'Leave the game'**
  String get netLeave;

  /// No description provided for @netConnecting.
  ///
  /// In en, this message translates to:
  /// **'Connecting…'**
  String get netConnecting;

  /// No description provided for @netOffline.
  ///
  /// In en, this message translates to:
  /// **'The server cannot be reached. Check your connection.'**
  String get netOffline;

  /// No description provided for @netVersion.
  ///
  /// In en, this message translates to:
  /// **'The others have another version of the game. Update it everywhere.'**
  String get netVersion;

  /// No description provided for @netNotFound.
  ///
  /// In en, this message translates to:
  /// **'There is no such room. Check the code.'**
  String get netNotFound;

  /// No description provided for @netFull.
  ///
  /// In en, this message translates to:
  /// **'The room is full.'**
  String get netFull;

  /// No description provided for @netRunning.
  ///
  /// In en, this message translates to:
  /// **'The game has already started.'**
  String get netRunning;

  /// No description provided for @netBusy.
  ///
  /// In en, this message translates to:
  /// **'The server is full, try again later.'**
  String get netBusy;

  /// No description provided for @netLost.
  ///
  /// In en, this message translates to:
  /// **'The connection was lost.'**
  String get netLost;

  /// No description provided for @netCreateLan.
  ///
  /// In en, this message translates to:
  /// **'Open over Wi-Fi without the internet'**
  String get netCreateLan;

  /// No description provided for @netLanHint.
  ///
  /// In en, this message translates to:
  /// **'Without the internet, the same Wi-Fi or a hotspot from one of you is enough. The host must stay in the app, the game runs through their device.'**
  String get netLanHint;

  /// No description provided for @netShareLan.
  ///
  /// In en, this message translates to:
  /// **'Tell the code to players on the same Wi-Fi. Keep the app open.'**
  String get netShareLan;

  /// No description provided for @netOtherCodes.
  ///
  /// In en, this message translates to:
  /// **'Cannot connect? Try: {codes}'**
  String netOtherCodes(String codes);

  /// No description provided for @netNoWifi.
  ///
  /// In en, this message translates to:
  /// **'This device is on no Wi-Fi. Connect it or turn on a hotspot.'**
  String get netNoWifi;

  /// No description provided for @netLanOffline.
  ///
  /// In en, this message translates to:
  /// **'The host\'s device does not answer. You must be on the same Wi-Fi, and the app needs access to the local network.'**
  String get netLanOffline;

  /// No description provided for @netOverTitle.
  ///
  /// In en, this message translates to:
  /// **'The game is over'**
  String get netOverTitle;

  /// No description provided for @netDrifted.
  ///
  /// In en, this message translates to:
  /// **'The game no longer runs the same for everyone. Better start again.'**
  String get netDrifted;

  /// No description provided for @netPlayerLeft.
  ///
  /// In en, this message translates to:
  /// **'{name} left'**
  String netPlayerLeft(String name);

  /// No description provided for @netWaitingFor.
  ///
  /// In en, this message translates to:
  /// **'Waiting for {name}'**
  String netWaitingFor(String name);

  /// No description provided for @statsToggle.
  ///
  /// In en, this message translates to:
  /// **'Anonymous statistics'**
  String get statsToggle;

  /// No description provided for @statsHint.
  ///
  /// In en, this message translates to:
  /// **'Counts of what gets used, no identifier and nothing personal.'**
  String get statsHint;

  /// No description provided for @rateApp.
  ///
  /// In en, this message translates to:
  /// **'Rate the game'**
  String get rateApp;

  /// No description provided for @contactAuthor.
  ///
  /// In en, this message translates to:
  /// **'Write to the author'**
  String get contactAuthor;

  /// No description provided for @modeFree.
  ///
  /// In en, this message translates to:
  /// **'Free ride'**
  String get modeFree;

  /// No description provided for @modeFreeHint.
  ///
  /// In en, this message translates to:
  /// **'The whole town, with shared jobs and police.'**
  String get modeFreeHint;

  /// No description provided for @modeSpy.
  ///
  /// In en, this message translates to:
  /// **'Spies'**
  String get modeSpy;

  /// No description provided for @spyDistrict.
  ///
  /// In en, this message translates to:
  /// **'District'**
  String get spyDistrict;

  /// No description provided for @spyRules.
  ///
  /// In en, this message translates to:
  /// **'You look like any walker, and so do the other players. Find them and take them down from behind (2 points, otherwise 1). Blend in: you walk the pavement like the rest. Killing a walker costs a point and everybody sees you for 10 s.'**
  String get spyRules;

  /// No description provided for @btnBlend.
  ///
  /// In en, this message translates to:
  /// **'Blend in'**
  String get btnBlend;

  /// No description provided for @spyHidden.
  ///
  /// In en, this message translates to:
  /// **'blended in'**
  String get spyHidden;

  /// No description provided for @spyOpen.
  ///
  /// In en, this message translates to:
  /// **'standing out'**
  String get spyOpen;

  /// No description provided for @spySeen.
  ///
  /// In en, this message translates to:
  /// **'everybody sees you: {seconds} s'**
  String spySeen(String seconds);

  /// No description provided for @spyOutside.
  ///
  /// In en, this message translates to:
  /// **'go back to the area'**
  String get spyOutside;

  /// No description provided for @spyOver.
  ///
  /// In en, this message translates to:
  /// **'End of the round'**
  String get spyOver;

  /// No description provided for @spyNext.
  ///
  /// In en, this message translates to:
  /// **'End of the round · next in {seconds} s'**
  String spyNext(String seconds);

  /// No description provided for @spyWins.
  ///
  /// In en, this message translates to:
  /// **'rounds won: {count}'**
  String spyWins(String count);

  /// No description provided for @msgSpyRound.
  ///
  /// In en, this message translates to:
  /// **'Round {round}: find the other players'**
  String msgSpyRound(String round);

  /// No description provided for @msgSpyKill.
  ///
  /// In en, this message translates to:
  /// **'{killer} → {victim} (+{points})'**
  String msgSpyKill(String killer, String victim, String points);

  /// No description provided for @msgSpyOut.
  ///
  /// In en, this message translates to:
  /// **'{victim}: out, no points'**
  String msgSpyOut(String victim);

  /// No description provided for @msgSpyWrong.
  ///
  /// In en, this message translates to:
  /// **'{name}: that was just a walker'**
  String msgSpyWrong(String name);

  /// No description provided for @msgSpyBlend.
  ///
  /// In en, this message translates to:
  /// **'You blend in'**
  String get msgSpyBlend;

  /// No description provided for @msgSpyNoWalk.
  ///
  /// In en, this message translates to:
  /// **'No pavement nearby'**
  String get msgSpyNoWalk;
}

class _AppLocalizationsDelegate extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) => <String>['cs', 'en'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'cs':
      return AppLocalizationsCs();
    case 'en':
      return AppLocalizationsEn();
  }

  throw FlutterError(
    'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
