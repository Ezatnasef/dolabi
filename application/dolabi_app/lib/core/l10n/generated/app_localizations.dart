import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'app_localizations_ar.dart';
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
/// import 'generated/app_localizations.dart';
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
  AppLocalizations(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppLocalizations? of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations);
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegate, GlobalCupertinoLocalizations.delegate,
  /// and GlobalWidgetsLocalizations.delegate.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
        delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
      ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[
    Locale('ar'),
    Locale('en'),
  ];

  /// No description provided for @appTitle.
  ///
  /// In en, this message translates to:
  /// **'Dolabi'**
  String get appTitle;

  /// No description provided for @welcomeTagline.
  ///
  /// In en, this message translates to:
  /// **'Your style, thoughtfully styled.'**
  String get welcomeTagline;

  /// No description provided for @welcomeSignIn.
  ///
  /// In en, this message translates to:
  /// **'Already have an account? Sign in'**
  String get welcomeSignIn;

  /// No description provided for @home.
  ///
  /// In en, this message translates to:
  /// **'Home'**
  String get home;

  /// No description provided for @closet.
  ///
  /// In en, this message translates to:
  /// **'Closet'**
  String get closet;

  /// No description provided for @outfits.
  ///
  /// In en, this message translates to:
  /// **'Outfits'**
  String get outfits;

  /// No description provided for @planner.
  ///
  /// In en, this message translates to:
  /// **'Planner'**
  String get planner;

  /// No description provided for @profile.
  ///
  /// In en, this message translates to:
  /// **'Profile'**
  String get profile;

  /// No description provided for @welcome.
  ///
  /// In en, this message translates to:
  /// **'Welcome to your style'**
  String get welcome;

  /// No description provided for @welcomeSubtitle.
  ///
  /// In en, this message translates to:
  /// **'A little more you, every day.'**
  String get welcomeSubtitle;

  /// No description provided for @goodMorning.
  ///
  /// In en, this message translates to:
  /// **'Good morning'**
  String get goodMorning;

  /// No description provided for @goodAfternoon.
  ///
  /// In en, this message translates to:
  /// **'Good afternoon'**
  String get goodAfternoon;

  /// No description provided for @goodEvening.
  ///
  /// In en, this message translates to:
  /// **'Good evening'**
  String get goodEvening;

  /// No description provided for @todaysEdit.
  ///
  /// In en, this message translates to:
  /// **'TODAY\'S EDIT'**
  String get todaysEdit;

  /// No description provided for @weatherFallback.
  ///
  /// In en, this message translates to:
  /// **'A lovely day to get dressed'**
  String get weatherFallback;

  /// No description provided for @weatherNote.
  ///
  /// In en, this message translates to:
  /// **'Weather is a local demo forecast'**
  String get weatherNote;

  /// No description provided for @outfitOfDay.
  ///
  /// In en, this message translates to:
  /// **'Outfit of the day'**
  String get outfitOfDay;

  /// No description provided for @discoverLook.
  ///
  /// In en, this message translates to:
  /// **'Discover your look'**
  String get discoverLook;

  /// No description provided for @quickActions.
  ///
  /// In en, this message translates to:
  /// **'Quick actions'**
  String get quickActions;

  /// No description provided for @addItem.
  ///
  /// In en, this message translates to:
  /// **'Add item'**
  String get addItem;

  /// No description provided for @planOutfit.
  ///
  /// In en, this message translates to:
  /// **'Plan outfit'**
  String get planOutfit;

  /// No description provided for @tryOn.
  ///
  /// In en, this message translates to:
  /// **'Try on'**
  String get tryOn;

  /// No description provided for @recentlyAdded.
  ///
  /// In en, this message translates to:
  /// **'Recently added'**
  String get recentlyAdded;

  /// No description provided for @seeAll.
  ///
  /// In en, this message translates to:
  /// **'See all'**
  String get seeAll;

  /// No description provided for @wardrobeHealth.
  ///
  /// In en, this message translates to:
  /// **'Wardrobe health'**
  String get wardrobeHealth;

  /// No description provided for @unwornInsight.
  ///
  /// In en, this message translates to:
  /// **'A few pieces are ready for a little love.'**
  String get unwornInsight;

  /// No description provided for @pieces.
  ///
  /// In en, this message translates to:
  /// **'pieces'**
  String get pieces;

  /// No description provided for @searchWardrobe.
  ///
  /// In en, this message translates to:
  /// **'Search your wardrobe'**
  String get searchWardrobe;

  /// No description provided for @all.
  ///
  /// In en, this message translates to:
  /// **'All'**
  String get all;

  /// No description provided for @favorites.
  ///
  /// In en, this message translates to:
  /// **'Favorites'**
  String get favorites;

  /// No description provided for @laundry.
  ///
  /// In en, this message translates to:
  /// **'Laundry'**
  String get laundry;

  /// No description provided for @noItems.
  ///
  /// In en, this message translates to:
  /// **'Your wardrobe starts here'**
  String get noItems;

  /// No description provided for @noItemsSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Add a favorite piece and your digital closet will come to life.'**
  String get noItemsSubtitle;

  /// No description provided for @clearFilters.
  ///
  /// In en, this message translates to:
  /// **'Clear filters'**
  String get clearFilters;

  /// No description provided for @save.
  ///
  /// In en, this message translates to:
  /// **'Save'**
  String get save;

  /// No description provided for @cancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get cancel;

  /// No description provided for @delete.
  ///
  /// In en, this message translates to:
  /// **'Delete'**
  String get delete;

  /// No description provided for @edit.
  ///
  /// In en, this message translates to:
  /// **'Edit'**
  String get edit;

  /// No description provided for @name.
  ///
  /// In en, this message translates to:
  /// **'Name'**
  String get name;

  /// No description provided for @city.
  ///
  /// In en, this message translates to:
  /// **'City'**
  String get city;

  /// No description provided for @gender.
  ///
  /// In en, this message translates to:
  /// **'Gender'**
  String get gender;

  /// No description provided for @stylePreferences.
  ///
  /// In en, this message translates to:
  /// **'Your style'**
  String get stylePreferences;

  /// No description provided for @casual.
  ///
  /// In en, this message translates to:
  /// **'Casual'**
  String get casual;

  /// No description provided for @university.
  ///
  /// In en, this message translates to:
  /// **'University'**
  String get university;

  /// No description provided for @smart.
  ///
  /// In en, this message translates to:
  /// **'Smart'**
  String get smart;

  /// No description provided for @sporty.
  ///
  /// In en, this message translates to:
  /// **'Sporty'**
  String get sporty;

  /// No description provided for @modest.
  ///
  /// In en, this message translates to:
  /// **'Modest'**
  String get modest;

  /// No description provided for @streetwear.
  ///
  /// In en, this message translates to:
  /// **'Streetwear'**
  String get streetwear;

  /// No description provided for @category.
  ///
  /// In en, this message translates to:
  /// **'Category'**
  String get category;

  /// No description provided for @color.
  ///
  /// In en, this message translates to:
  /// **'Color'**
  String get color;

  /// No description provided for @colorHue.
  ///
  /// In en, this message translates to:
  /// **'Hue'**
  String get colorHue;

  /// No description provided for @colorSaturation.
  ///
  /// In en, this message translates to:
  /// **'Saturation'**
  String get colorSaturation;

  /// No description provided for @colorBrightness.
  ///
  /// In en, this message translates to:
  /// **'Brightness'**
  String get colorBrightness;

  /// No description provided for @colorIvory.
  ///
  /// In en, this message translates to:
  /// **'Ivory'**
  String get colorIvory;

  /// No description provided for @colorBlack.
  ///
  /// In en, this message translates to:
  /// **'Black'**
  String get colorBlack;

  /// No description provided for @colorSage.
  ///
  /// In en, this message translates to:
  /// **'Sage'**
  String get colorSage;

  /// No description provided for @colorBlue.
  ///
  /// In en, this message translates to:
  /// **'Blue'**
  String get colorBlue;

  /// No description provided for @colorRose.
  ///
  /// In en, this message translates to:
  /// **'Rose'**
  String get colorRose;

  /// No description provided for @colorCamel.
  ///
  /// In en, this message translates to:
  /// **'Camel'**
  String get colorCamel;

  /// No description provided for @colorLilac.
  ///
  /// In en, this message translates to:
  /// **'Lilac'**
  String get colorLilac;

  /// No description provided for @colorWhite.
  ///
  /// In en, this message translates to:
  /// **'White'**
  String get colorWhite;

  /// No description provided for @colorSand.
  ///
  /// In en, this message translates to:
  /// **'Sand'**
  String get colorSand;

  /// No description provided for @colorInk.
  ///
  /// In en, this message translates to:
  /// **'Ink'**
  String get colorInk;

  /// No description provided for @colorDenim.
  ///
  /// In en, this message translates to:
  /// **'Denim'**
  String get colorDenim;

  /// No description provided for @colorChestnut.
  ///
  /// In en, this message translates to:
  /// **'Chestnut'**
  String get colorChestnut;

  /// No description provided for @colorOlive.
  ///
  /// In en, this message translates to:
  /// **'Olive'**
  String get colorOlive;

  /// No description provided for @season.
  ///
  /// In en, this message translates to:
  /// **'Season'**
  String get season;

  /// No description provided for @material.
  ///
  /// In en, this message translates to:
  /// **'Material'**
  String get material;

  /// No description provided for @materialLinen.
  ///
  /// In en, this message translates to:
  /// **'Linen'**
  String get materialLinen;

  /// No description provided for @materialCotton.
  ///
  /// In en, this message translates to:
  /// **'Cotton'**
  String get materialCotton;

  /// No description provided for @materialLinenBlend.
  ///
  /// In en, this message translates to:
  /// **'Linen blend'**
  String get materialLinenBlend;

  /// No description provided for @materialDenim.
  ///
  /// In en, this message translates to:
  /// **'Denim'**
  String get materialDenim;

  /// No description provided for @materialCottonKnit.
  ///
  /// In en, this message translates to:
  /// **'Cotton knit'**
  String get materialCottonKnit;

  /// No description provided for @materialCanvas.
  ///
  /// In en, this message translates to:
  /// **'Canvas'**
  String get materialCanvas;

  /// No description provided for @materialLeather.
  ///
  /// In en, this message translates to:
  /// **'Leather'**
  String get materialLeather;

  /// No description provided for @materialVeganLeather.
  ///
  /// In en, this message translates to:
  /// **'Vegan leather'**
  String get materialVeganLeather;

  /// No description provided for @materialViscose.
  ///
  /// In en, this message translates to:
  /// **'Viscose'**
  String get materialViscose;

  /// No description provided for @brand.
  ///
  /// In en, this message translates to:
  /// **'Brand'**
  String get brand;

  /// No description provided for @notes.
  ///
  /// In en, this message translates to:
  /// **'Notes'**
  String get notes;

  /// No description provided for @spring.
  ///
  /// In en, this message translates to:
  /// **'Spring'**
  String get spring;

  /// No description provided for @summer.
  ///
  /// In en, this message translates to:
  /// **'Summer'**
  String get summer;

  /// No description provided for @autumn.
  ///
  /// In en, this message translates to:
  /// **'Autumn'**
  String get autumn;

  /// No description provided for @winter.
  ///
  /// In en, this message translates to:
  /// **'Winter'**
  String get winter;

  /// No description provided for @tops.
  ///
  /// In en, this message translates to:
  /// **'Tops'**
  String get tops;

  /// No description provided for @bottoms.
  ///
  /// In en, this message translates to:
  /// **'Bottoms'**
  String get bottoms;

  /// No description provided for @dresses.
  ///
  /// In en, this message translates to:
  /// **'Dresses'**
  String get dresses;

  /// No description provided for @outerwear.
  ///
  /// In en, this message translates to:
  /// **'Outerwear'**
  String get outerwear;

  /// No description provided for @shoes.
  ///
  /// In en, this message translates to:
  /// **'Shoes'**
  String get shoes;

  /// No description provided for @bags.
  ///
  /// In en, this message translates to:
  /// **'Bags'**
  String get bags;

  /// No description provided for @accessories.
  ///
  /// In en, this message translates to:
  /// **'Accessories'**
  String get accessories;

  /// No description provided for @suggestedLooks.
  ///
  /// In en, this message translates to:
  /// **'Made for today'**
  String get suggestedLooks;

  /// No description provided for @savedLooks.
  ///
  /// In en, this message translates to:
  /// **'Saved looks'**
  String get savedLooks;

  /// No description provided for @occasion.
  ///
  /// In en, this message translates to:
  /// **'Occasion'**
  String get occasion;

  /// No description provided for @work.
  ///
  /// In en, this message translates to:
  /// **'Work'**
  String get work;

  /// No description provided for @business.
  ///
  /// In en, this message translates to:
  /// **'Business'**
  String get business;

  /// No description provided for @formal.
  ///
  /// In en, this message translates to:
  /// **'Formal'**
  String get formal;

  /// No description provided for @wedding.
  ///
  /// In en, this message translates to:
  /// **'Wedding'**
  String get wedding;

  /// No description provided for @sport.
  ///
  /// In en, this message translates to:
  /// **'Sport'**
  String get sport;

  /// No description provided for @party.
  ///
  /// In en, this message translates to:
  /// **'Party'**
  String get party;

  /// No description provided for @date.
  ///
  /// In en, this message translates to:
  /// **'Date'**
  String get date;

  /// No description provided for @travel.
  ///
  /// In en, this message translates to:
  /// **'Travel'**
  String get travel;

  /// No description provided for @prayer.
  ///
  /// In en, this message translates to:
  /// **'Prayer'**
  String get prayer;

  /// No description provided for @dinner.
  ///
  /// In en, this message translates to:
  /// **'Dinner'**
  String get dinner;

  /// No description provided for @familyGathering.
  ///
  /// In en, this message translates to:
  /// **'Family Gathering'**
  String get familyGathering;

  /// No description provided for @interview.
  ///
  /// In en, this message translates to:
  /// **'Interview'**
  String get interview;

  /// No description provided for @graduation.
  ///
  /// In en, this message translates to:
  /// **'Graduation'**
  String get graduation;

  /// No description provided for @wearToday.
  ///
  /// In en, this message translates to:
  /// **'Wear today'**
  String get wearToday;

  /// No description provided for @buildLook.
  ///
  /// In en, this message translates to:
  /// **'Build a look'**
  String get buildLook;

  /// No description provided for @demoSoftSunday.
  ///
  /// In en, this message translates to:
  /// **'Soft Sunday'**
  String get demoSoftSunday;

  /// No description provided for @demoCityPolished.
  ///
  /// In en, this message translates to:
  /// **'City Polished'**
  String get demoCityPolished;

  /// No description provided for @outfitBuilderReason.
  ///
  /// In en, this message translates to:
  /// **'Your own combination'**
  String get outfitBuilderReason;

  /// No description provided for @noSavedLooks.
  ///
  /// In en, this message translates to:
  /// **'No saved looks yet'**
  String get noSavedLooks;

  /// No description provided for @plannerTitle.
  ///
  /// In en, this message translates to:
  /// **'Your style, on schedule'**
  String get plannerTitle;

  /// No description provided for @tapDate.
  ///
  /// In en, this message translates to:
  /// **'Choose a day to plan an outfit'**
  String get tapDate;

  /// No description provided for @noPlan.
  ///
  /// In en, this message translates to:
  /// **'Nothing planned for this day'**
  String get noPlan;

  /// No description provided for @tryOnTitle.
  ///
  /// In en, this message translates to:
  /// **'See it on you'**
  String get tryOnTitle;

  /// No description provided for @privacyNote.
  ///
  /// In en, this message translates to:
  /// **'Your photos stay on this device unless you choose to share them. Try-on results are stored locally; Kaggle processing happens outside Dolabi.'**
  String get privacyNote;

  /// No description provided for @classifierUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Photo saved on this device. Dolabi couldn\'t suggest reliable tags; choose the category and details yourself.'**
  String get classifierUnavailable;

  /// No description provided for @classifierLowConfidence.
  ///
  /// In en, this message translates to:
  /// **'The suggested tags may not be accurate. Choose the correct category and review them before saving.'**
  String get classifierLowConfidence;

  /// No description provided for @classifierTagsApplied.
  ///
  /// In en, this message translates to:
  /// **'Suggested tags added. Please review them before saving.'**
  String get classifierTagsApplied;

  /// No description provided for @addPersonPhoto.
  ///
  /// In en, this message translates to:
  /// **'Add your photo'**
  String get addPersonPhoto;

  /// No description provided for @generatePreview.
  ///
  /// In en, this message translates to:
  /// **'Generate preview'**
  String get generatePreview;

  /// No description provided for @previewReady.
  ///
  /// In en, this message translates to:
  /// **'Your preview is ready'**
  String get previewReady;

  /// No description provided for @profileTitle.
  ///
  /// In en, this message translates to:
  /// **'Your style profile'**
  String get profileTitle;

  /// No description provided for @settings.
  ///
  /// In en, this message translates to:
  /// **'Settings'**
  String get settings;

  /// No description provided for @theme.
  ///
  /// In en, this message translates to:
  /// **'Appearance'**
  String get theme;

  /// No description provided for @system.
  ///
  /// In en, this message translates to:
  /// **'System'**
  String get system;

  /// No description provided for @light.
  ///
  /// In en, this message translates to:
  /// **'Light'**
  String get light;

  /// No description provided for @dark.
  ///
  /// In en, this message translates to:
  /// **'Dark'**
  String get dark;

  /// No description provided for @language.
  ///
  /// In en, this message translates to:
  /// **'Language'**
  String get language;

  /// No description provided for @english.
  ///
  /// In en, this message translates to:
  /// **'English'**
  String get english;

  /// No description provided for @arabic.
  ///
  /// In en, this message translates to:
  /// **'العربية'**
  String get arabic;

  /// No description provided for @temperatureUnit.
  ///
  /// In en, this message translates to:
  /// **'Temperature'**
  String get temperatureUnit;

  /// No description provided for @notifications.
  ///
  /// In en, this message translates to:
  /// **'Notifications'**
  String get notifications;

  /// No description provided for @celsius.
  ///
  /// In en, this message translates to:
  /// **'Celsius'**
  String get celsius;

  /// No description provided for @fahrenheit.
  ///
  /// In en, this message translates to:
  /// **'Fahrenheit'**
  String get fahrenheit;

  /// No description provided for @statsTitle.
  ///
  /// In en, this message translates to:
  /// **'Your wardrobe, at a glance'**
  String get statsTitle;

  /// No description provided for @laundryTitle.
  ///
  /// In en, this message translates to:
  /// **'Freshen up your rotation'**
  String get laundryTitle;

  /// No description provided for @markClean.
  ///
  /// In en, this message translates to:
  /// **'Mark all clean'**
  String get markClean;

  /// No description provided for @emptyLaundry.
  ///
  /// In en, this message translates to:
  /// **'Everything is fresh'**
  String get emptyLaundry;

  /// No description provided for @about.
  ///
  /// In en, this message translates to:
  /// **'About Dolabi'**
  String get about;

  /// No description provided for @exportBackup.
  ///
  /// In en, this message translates to:
  /// **'Export wardrobe backup'**
  String get exportBackup;

  /// No description provided for @importBackup.
  ///
  /// In en, this message translates to:
  /// **'Import wardrobe backup'**
  String get importBackup;

  /// No description provided for @clearData.
  ///
  /// In en, this message translates to:
  /// **'Clear all data'**
  String get clearData;

  /// No description provided for @onboardingNext.
  ///
  /// In en, this message translates to:
  /// **'Next'**
  String get onboardingNext;

  /// No description provided for @skip.
  ///
  /// In en, this message translates to:
  /// **'Skip'**
  String get skip;

  /// No description provided for @getStarted.
  ///
  /// In en, this message translates to:
  /// **'Get started'**
  String get getStarted;

  /// No description provided for @digitizeTitle.
  ///
  /// In en, this message translates to:
  /// **'A closet that knows you'**
  String get digitizeTitle;

  /// No description provided for @digitizeDescription.
  ///
  /// In en, this message translates to:
  /// **'Bring your wardrobe together, one piece at a time.'**
  String get digitizeDescription;

  /// No description provided for @outfitsTitle.
  ///
  /// In en, this message translates to:
  /// **'Good outfits, less guesswork'**
  String get outfitsTitle;

  /// No description provided for @outfitsDescription.
  ///
  /// In en, this message translates to:
  /// **'Discover looks that match your day, weather and style.'**
  String get outfitsDescription;

  /// No description provided for @virtualTitle.
  ///
  /// In en, this message translates to:
  /// **'Picture the possibility'**
  String get virtualTitle;

  /// No description provided for @virtualDescription.
  ///
  /// In en, this message translates to:
  /// **'Your photo stays on this device. Virtual try-on is coming soon.'**
  String get virtualDescription;

  /// No description provided for @analyzing.
  ///
  /// In en, this message translates to:
  /// **'Finding the details…'**
  String get analyzing;

  /// No description provided for @tryAgain.
  ///
  /// In en, this message translates to:
  /// **'Try again'**
  String get tryAgain;

  /// No description provided for @errorGeneric.
  ///
  /// In en, this message translates to:
  /// **'Something went wrong. Please try again.'**
  String get errorGeneric;

  /// No description provided for @noPersonPhoto.
  ///
  /// In en, this message translates to:
  /// **'Add a photo in your profile to try on a look.'**
  String get noPersonPhoto;

  /// No description provided for @itemsInLaundry.
  ///
  /// In en, this message translates to:
  /// **'Items in laundry'**
  String get itemsInLaundry;

  /// No description provided for @totalItems.
  ///
  /// In en, this message translates to:
  /// **'Total pieces'**
  String get totalItems;

  /// No description provided for @wornMost.
  ///
  /// In en, this message translates to:
  /// **'Most worn'**
  String get wornMost;

  /// No description provided for @costPerWear.
  ///
  /// In en, this message translates to:
  /// **'Cost per wear'**
  String get costPerWear;

  /// No description provided for @rainy.
  ///
  /// In en, this message translates to:
  /// **'Rainy'**
  String get rainy;

  /// No description provided for @sunny.
  ///
  /// In en, this message translates to:
  /// **'Sunny'**
  String get sunny;

  /// No description provided for @cloudy.
  ///
  /// In en, this message translates to:
  /// **'Cloudy'**
  String get cloudy;

  /// No description provided for @breezy.
  ///
  /// In en, this message translates to:
  /// **'Breezy'**
  String get breezy;

  /// No description provided for @foggy.
  ///
  /// In en, this message translates to:
  /// **'Foggy'**
  String get foggy;

  /// No description provided for @drizzle.
  ///
  /// In en, this message translates to:
  /// **'Drizzle'**
  String get drizzle;

  /// No description provided for @snowy.
  ///
  /// In en, this message translates to:
  /// **'Snowy'**
  String get snowy;

  /// No description provided for @thunderstorm.
  ///
  /// In en, this message translates to:
  /// **'Thunderstorm'**
  String get thunderstorm;

  /// No description provided for @weatherAttribution.
  ///
  /// In en, this message translates to:
  /// **'Weather data by Open-Meteo.com'**
  String get weatherAttribution;

  /// No description provided for @nameHint.
  ///
  /// In en, this message translates to:
  /// **'What should we call you?'**
  String get nameHint;

  /// No description provided for @cityHint.
  ///
  /// In en, this message translates to:
  /// **'e.g. Cairo'**
  String get cityHint;

  /// No description provided for @genderWoman.
  ///
  /// In en, this message translates to:
  /// **'Woman'**
  String get genderWoman;

  /// No description provided for @genderMan.
  ///
  /// In en, this message translates to:
  /// **'Man'**
  String get genderMan;

  /// No description provided for @genderOther.
  ///
  /// In en, this message translates to:
  /// **'Prefer not to say'**
  String get genderOther;

  /// No description provided for @newItem.
  ///
  /// In en, this message translates to:
  /// **'New wardrobe piece'**
  String get newItem;

  /// No description provided for @pickImage.
  ///
  /// In en, this message translates to:
  /// **'Choose a photo'**
  String get pickImage;

  /// No description provided for @categoryRequired.
  ///
  /// In en, this message translates to:
  /// **'Choose a category'**
  String get categoryRequired;

  /// No description provided for @emptySlot.
  ///
  /// In en, this message translates to:
  /// **'Choose a piece'**
  String get emptySlot;

  /// No description provided for @outfitName.
  ///
  /// In en, this message translates to:
  /// **'Look name'**
  String get outfitName;

  /// No description provided for @saveLook.
  ///
  /// In en, this message translates to:
  /// **'Save look'**
  String get saveLook;

  /// No description provided for @appearance.
  ///
  /// In en, this message translates to:
  /// **'Appearance'**
  String get appearance;

  /// No description provided for @remove.
  ///
  /// In en, this message translates to:
  /// **'Remove'**
  String get remove;

  /// No description provided for @noForecast.
  ///
  /// In en, this message translates to:
  /// **'Forecast details are illustrative'**
  String get noForecast;

  /// No description provided for @permissionTitle.
  ///
  /// In en, this message translates to:
  /// **'A little permission'**
  String get permissionTitle;

  /// No description provided for @permissionCamera.
  ///
  /// In en, this message translates to:
  /// **'Allow camera access to photograph wardrobe pieces.'**
  String get permissionCamera;

  /// No description provided for @permissionPhotos.
  ///
  /// In en, this message translates to:
  /// **'Allow photo access to choose an image from your library.'**
  String get permissionPhotos;

  /// No description provided for @permissionLocation.
  ///
  /// In en, this message translates to:
  /// **'Enter a city instead, or allow location while using Dolabi.'**
  String get permissionLocation;

  /// No description provided for @onboardingProfile.
  ///
  /// In en, this message translates to:
  /// **'Make it yours'**
  String get onboardingProfile;

  /// No description provided for @completeProfile.
  ///
  /// In en, this message translates to:
  /// **'Create my wardrobe'**
  String get completeProfile;

  /// No description provided for @categoryBreakdown.
  ///
  /// In en, this message translates to:
  /// **'Pieces by category'**
  String get categoryBreakdown;

  /// No description provided for @outfitReasonWarm.
  ///
  /// In en, this message translates to:
  /// **'A light, breathable look for the warm weather'**
  String get outfitReasonWarm;

  /// No description provided for @outfitReasonCool.
  ///
  /// In en, this message translates to:
  /// **'A layered look for a cooler day'**
  String get outfitReasonCool;

  /// No description provided for @outfitReasonRain.
  ///
  /// In en, this message translates to:
  /// **'A practical look for rainy weather'**
  String get outfitReasonRain;

  /// No description provided for @outfitReasonMild.
  ///
  /// In en, this message translates to:
  /// **'An easy, polished look for today'**
  String get outfitReasonMild;

  /// No description provided for @suggestedLookNumber.
  ///
  /// In en, this message translates to:
  /// **'Look {number}'**
  String suggestedLookNumber(int number);

  /// No description provided for @profileSaved.
  ///
  /// In en, this message translates to:
  /// **'Profile saved'**
  String get profileSaved;

  /// No description provided for @profileDescription.
  ///
  /// In en, this message translates to:
  /// **'Your preferences help shape the suggestions you see.'**
  String get profileDescription;

  /// No description provided for @search.
  ///
  /// In en, this message translates to:
  /// **'Search'**
  String get search;

  /// No description provided for @gridView.
  ///
  /// In en, this message translates to:
  /// **'Grid view'**
  String get gridView;

  /// No description provided for @listView.
  ///
  /// In en, this message translates to:
  /// **'List view'**
  String get listView;

  /// No description provided for @sortNewest.
  ///
  /// In en, this message translates to:
  /// **'Newest'**
  String get sortNewest;

  /// No description provided for @sortMostWorn.
  ///
  /// In en, this message translates to:
  /// **'Most worn'**
  String get sortMostWorn;

  /// No description provided for @sortLeastWorn.
  ///
  /// In en, this message translates to:
  /// **'Least worn'**
  String get sortLeastWorn;

  /// No description provided for @filterCategory.
  ///
  /// In en, this message translates to:
  /// **'Category'**
  String get filterCategory;

  /// No description provided for @filterColor.
  ///
  /// In en, this message translates to:
  /// **'Color'**
  String get filterColor;

  /// No description provided for @filterSeason.
  ///
  /// In en, this message translates to:
  /// **'Season'**
  String get filterSeason;

  /// No description provided for @filterStyle.
  ///
  /// In en, this message translates to:
  /// **'Style'**
  String get filterStyle;

  /// No description provided for @onLaundry.
  ///
  /// In en, this message translates to:
  /// **'In laundry'**
  String get onLaundry;

  /// No description provided for @markLaundry.
  ///
  /// In en, this message translates to:
  /// **'Add to laundry'**
  String get markLaundry;

  /// No description provided for @markItemClean.
  ///
  /// In en, this message translates to:
  /// **'Mark this item clean'**
  String get markItemClean;

  /// No description provided for @laundryStartedAt.
  ///
  /// In en, this message translates to:
  /// **'Laundry started'**
  String get laundryStartedAt;

  /// No description provided for @expectedAvailableAt.
  ///
  /// In en, this message translates to:
  /// **'Expected available'**
  String get expectedAvailableAt;

  /// No description provided for @laundryReadyNow.
  ///
  /// In en, this message translates to:
  /// **'Expected laundry time has passed'**
  String get laundryReadyNow;

  /// No description provided for @laundryUnavailableMessage.
  ///
  /// In en, this message translates to:
  /// **'This item cannot be used right now because it is in laundry. Confirm that it is ready before using it.'**
  String get laundryUnavailableMessage;

  /// No description provided for @laundryNotificationTitle.
  ///
  /// In en, this message translates to:
  /// **'Dolabi - Laundry'**
  String get laundryNotificationTitle;

  /// No description provided for @laundryNotificationBody.
  ///
  /// In en, this message translates to:
  /// **'{name} is expected to be ready. Confirm that washing and drying are complete.'**
  String laundryNotificationBody(String name);

  /// No description provided for @location.
  ///
  /// In en, this message translates to:
  /// **'Location'**
  String get location;

  /// No description provided for @environment.
  ///
  /// In en, this message translates to:
  /// **'Environment'**
  String get environment;

  /// No description provided for @indoor.
  ///
  /// In en, this message translates to:
  /// **'Indoor'**
  String get indoor;

  /// No description provided for @outdoor.
  ///
  /// In en, this message translates to:
  /// **'Outdoor'**
  String get outdoor;

  /// No description provided for @both.
  ///
  /// In en, this message translates to:
  /// **'Both'**
  String get both;

  /// No description provided for @locationUniversityCampus.
  ///
  /// In en, this message translates to:
  /// **'University Campus'**
  String get locationUniversityCampus;

  /// No description provided for @locationOffice.
  ///
  /// In en, this message translates to:
  /// **'Office'**
  String get locationOffice;

  /// No description provided for @locationRestaurant.
  ///
  /// In en, this message translates to:
  /// **'Restaurant'**
  String get locationRestaurant;

  /// No description provided for @locationCafe.
  ///
  /// In en, this message translates to:
  /// **'Café'**
  String get locationCafe;

  /// No description provided for @locationShoppingMall.
  ///
  /// In en, this message translates to:
  /// **'Shopping Mall'**
  String get locationShoppingMall;

  /// No description provided for @locationWeddingHall.
  ///
  /// In en, this message translates to:
  /// **'Wedding Hall'**
  String get locationWeddingHall;

  /// No description provided for @locationBeach.
  ///
  /// In en, this message translates to:
  /// **'Beach'**
  String get locationBeach;

  /// No description provided for @locationGym.
  ///
  /// In en, this message translates to:
  /// **'Gym'**
  String get locationGym;

  /// No description provided for @locationHome.
  ///
  /// In en, this message translates to:
  /// **'Home'**
  String get locationHome;

  /// No description provided for @locationOutdoorEvent.
  ///
  /// In en, this message translates to:
  /// **'Outdoor Event'**
  String get locationOutdoorEvent;

  /// No description provided for @locationTravelDestination.
  ///
  /// In en, this message translates to:
  /// **'Travel Destination'**
  String get locationTravelDestination;

  /// No description provided for @locationConferenceVenue.
  ///
  /// In en, this message translates to:
  /// **'Conference Venue'**
  String get locationConferenceVenue;

  /// No description provided for @locationSchool.
  ///
  /// In en, this message translates to:
  /// **'School'**
  String get locationSchool;

  /// No description provided for @locationHospital.
  ///
  /// In en, this message translates to:
  /// **'Hospital or Clinic'**
  String get locationHospital;

  /// No description provided for @markFavorite.
  ///
  /// In en, this message translates to:
  /// **'Add to favorites'**
  String get markFavorite;

  /// No description provided for @unmarkFavorite.
  ///
  /// In en, this message translates to:
  /// **'Remove from favorites'**
  String get unmarkFavorite;

  /// No description provided for @saveSuccess.
  ///
  /// In en, this message translates to:
  /// **'Saved to your wardrobe'**
  String get saveSuccess;

  /// No description provided for @feedbackLike.
  ///
  /// In en, this message translates to:
  /// **'Like'**
  String get feedbackLike;

  /// No description provided for @feedbackDislike.
  ///
  /// In en, this message translates to:
  /// **'Not for me'**
  String get feedbackDislike;

  /// No description provided for @feedbackRate.
  ///
  /// In en, this message translates to:
  /// **'Rate this look'**
  String get feedbackRate;

  /// No description provided for @feedbackThanks.
  ///
  /// In en, this message translates to:
  /// **'Thanks — your preferences were updated'**
  String get feedbackThanks;

  /// No description provided for @feedbackRating.
  ///
  /// In en, this message translates to:
  /// **'Your rating'**
  String get feedbackRating;

  /// No description provided for @deleteConfirm.
  ///
  /// In en, this message translates to:
  /// **'Delete this piece from your wardrobe?'**
  String get deleteConfirm;

  /// No description provided for @notWornYet.
  ///
  /// In en, this message translates to:
  /// **'Not worn yet'**
  String get notWornYet;

  /// No description provided for @wornCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =0{Not worn yet} =1{Worn once} other{Worn {count} times}}'**
  String wornCount(num count);

  /// No description provided for @forecast.
  ///
  /// In en, this message translates to:
  /// **'5-day forecast'**
  String get forecast;

  /// No description provided for @statsInsight.
  ///
  /// In en, this message translates to:
  /// **'The best wardrobe is the one you love to wear.'**
  String get statsInsight;

  /// No description provided for @days.
  ///
  /// In en, this message translates to:
  /// **'days'**
  String get days;

  /// No description provided for @tryOnGenerated.
  ///
  /// In en, this message translates to:
  /// **'Your virtual try-on preview'**
  String get tryOnGenerated;

  /// No description provided for @tryOnPrivacyNotice.
  ///
  /// In en, this message translates to:
  /// **'Dolabi does not run inference or upload photos. If you choose to share your person and garment images with Kaggle, they leave this device and are processed by a third party. Use a private Kaggle dataset and remove it and notebook outputs yourself; Dolabi cannot delete remote copies.'**
  String get tryOnPrivacyNotice;

  /// No description provided for @tryOnModelLimit.
  ///
  /// In en, this message translates to:
  /// **'The pinned CatVTON workflow is limited to upper-body garments. Lower-body garments and dresses are not supported, and representative male and female results have not yet been validated.'**
  String get tryOnModelLimit;

  /// No description provided for @tryOnSelectTop.
  ///
  /// In en, this message translates to:
  /// **'Choose one top from your wardrobe.'**
  String get tryOnSelectTop;

  /// No description provided for @tryOnCreateJob.
  ///
  /// In en, this message translates to:
  /// **'Prepare free Kaggle try-on'**
  String get tryOnCreateJob;

  /// No description provided for @tryOnConsentTitle.
  ///
  /// In en, this message translates to:
  /// **'Prepare images for Kaggle?'**
  String get tryOnConsentTitle;

  /// No description provided for @tryOnConsentMessage.
  ///
  /// In en, this message translates to:
  /// **'Dolabi will validate your images and let you mark the clothing area locally. It then places one ZIP package in the system share sheet. Nothing is uploaded automatically. Save it locally, and upload it only to your private Kaggle Dataset if you choose to run inference; Kaggle will process the images outside Dolabi.'**
  String get tryOnConsentMessage;

  /// No description provided for @tryOnWaitingInference.
  ///
  /// In en, this message translates to:
  /// **'Waiting for you to run inference in Kaggle. Dolabi is not processing these images.'**
  String get tryOnWaitingInference;

  /// No description provided for @tryOnNotebookGuidance.
  ///
  /// In en, this message translates to:
  /// **'Free manual workflow'**
  String get tryOnNotebookGuidance;

  /// No description provided for @tryOnStepOne.
  ///
  /// In en, this message translates to:
  /// **'Create and save/share the single ZIP. Extract it on your device so you can select catvton_kaggle.ipynb separately; the ZIP itself contains person.png, garment.png, manual_mask.png, and instructions.'**
  String get tryOnStepOne;

  /// No description provided for @tryOnStepTwo.
  ///
  /// In en, this message translates to:
  /// **'Sign in to Kaggle, import catvton_kaggle.ipynb, add the ZIP as a private dataset input, and select a free Tesla T4 GPU. Kaggle may require you to enable notebook Internet for the pinned model downloads.'**
  String get tryOnStepTwo;

  /// No description provided for @tryOnStepThree.
  ///
  /// In en, this message translates to:
  /// **'Run the notebook cells in order. Inspect the black-and-white mask (white replaces clothing; black preserves the image) before running inference. CatVTON supports upper-body garments only.'**
  String get tryOnStepThree;

  /// No description provided for @tryOnStepFour.
  ///
  /// In en, this message translates to:
  /// **'Download catvton_result.png, return to Dolabi, import it from Photos or Files, review it, then explicitly save or discard it.'**
  String get tryOnStepFour;

  /// No description provided for @tryOnShareInputs.
  ///
  /// In en, this message translates to:
  /// **'Create Kaggle package (ZIP)'**
  String get tryOnShareInputs;

  /// No description provided for @tryOnShareCancelled.
  ///
  /// In en, this message translates to:
  /// **'Sharing was cancelled. No images were sent.'**
  String get tryOnShareCancelled;

  /// No description provided for @tryOnOpenKaggle.
  ///
  /// In en, this message translates to:
  /// **'Open Kaggle'**
  String get tryOnOpenKaggle;

  /// No description provided for @tryOnMaskTitle.
  ///
  /// In en, this message translates to:
  /// **'Mark the clothing area'**
  String get tryOnMaskTitle;

  /// No description provided for @tryOnMaskInstructions.
  ///
  /// In en, this message translates to:
  /// **'Paint only the clothing region CatVTON should replace. Red shows the marked area; use Erase to correct it, then switch to black-and-white mask view and inspect before continuing.'**
  String get tryOnMaskInstructions;

  /// No description provided for @tryOnMaskBrush.
  ///
  /// In en, this message translates to:
  /// **'Paint'**
  String get tryOnMaskBrush;

  /// No description provided for @tryOnMaskErase.
  ///
  /// In en, this message translates to:
  /// **'Erase'**
  String get tryOnMaskErase;

  /// No description provided for @tryOnMaskClear.
  ///
  /// In en, this message translates to:
  /// **'Clear mask'**
  String get tryOnMaskClear;

  /// No description provided for @tryOnMaskShowOnly.
  ///
  /// In en, this message translates to:
  /// **'Show black-and-white mask'**
  String get tryOnMaskShowOnly;

  /// No description provided for @tryOnMaskContinue.
  ///
  /// In en, this message translates to:
  /// **'Use this mask'**
  String get tryOnMaskContinue;

  /// No description provided for @tryOnImportGallery.
  ///
  /// In en, this message translates to:
  /// **'Import result from Photos'**
  String get tryOnImportGallery;

  /// No description provided for @tryOnImportFile.
  ///
  /// In en, this message translates to:
  /// **'Import result from Files'**
  String get tryOnImportFile;

  /// No description provided for @tryOnImportConsentTitle.
  ///
  /// In en, this message translates to:
  /// **'Confirm the result source'**
  String get tryOnImportConsentTitle;

  /// No description provided for @tryOnImportConsentMessage.
  ///
  /// In en, this message translates to:
  /// **'Only continue if this is a real image generated by the pinned CatVTON Kaggle notebook, not a mock, sample, or edited placeholder. Dolabi validates the image but cannot verify which model created it.'**
  String get tryOnImportConsentMessage;

  /// No description provided for @tryOnPreviewImported.
  ///
  /// In en, this message translates to:
  /// **'User-imported image — model source is not verified by Dolabi'**
  String get tryOnPreviewImported;

  /// No description provided for @tryOnSaveResult.
  ///
  /// In en, this message translates to:
  /// **'Save result on this device'**
  String get tryOnSaveResult;

  /// No description provided for @tryOnDiscardResult.
  ///
  /// In en, this message translates to:
  /// **'Discard imported result'**
  String get tryOnDiscardResult;

  /// No description provided for @tryOnDeleteResult.
  ///
  /// In en, this message translates to:
  /// **'Delete saved result'**
  String get tryOnDeleteResult;

  /// No description provided for @tryOnResultSaved.
  ///
  /// In en, this message translates to:
  /// **'Result saved privately on this device for the current account.'**
  String get tryOnResultSaved;

  /// No description provided for @tryOnResultDeleted.
  ///
  /// In en, this message translates to:
  /// **'Saved result and its local image were deleted.'**
  String get tryOnResultDeleted;

  /// No description provided for @tryOnNoSavedResults.
  ///
  /// In en, this message translates to:
  /// **'No saved try-on results for this account on this device.'**
  String get tryOnNoSavedResults;

  /// No description provided for @tryOnGarmentPhotoRequired.
  ///
  /// In en, this message translates to:
  /// **'Add a photo to this wardrobe item before using it for a try-on.'**
  String get tryOnGarmentPhotoRequired;

  /// No description provided for @tryOnInputNotSupported.
  ///
  /// In en, this message translates to:
  /// **'Choose a valid PNG, JPEG, or WebP image smaller than 20 MB and no larger than 40 million pixels.'**
  String get tryOnInputNotSupported;

  /// No description provided for @tryOnPersonPhotoPreview.
  ///
  /// In en, this message translates to:
  /// **'Person photo preview'**
  String get tryOnPersonPhotoPreview;

  /// No description provided for @tryOnSelectedGarmentPreview.
  ///
  /// In en, this message translates to:
  /// **'Selected garment preview'**
  String get tryOnSelectedGarmentPreview;

  /// No description provided for @tryOnJobFailed.
  ///
  /// In en, this message translates to:
  /// **'The image could not be validated or imported. No result was saved.'**
  String get tryOnJobFailed;

  /// No description provided for @tryOnDeleteConfirm.
  ///
  /// In en, this message translates to:
  /// **'Delete this saved result and its local image?'**
  String get tryOnDeleteConfirm;

  /// No description provided for @tryOnLocalOnly.
  ///
  /// In en, this message translates to:
  /// **'Saved results stay on this device and are separated by account. Guest results are not linked to a signed-in account.'**
  String get tryOnLocalOnly;

  /// No description provided for @tryOnKaggleUrlUnavailable.
  ///
  /// In en, this message translates to:
  /// **'No hosted copy of the prepared notebook exists. Share the notebook file from Dolabi, then open Kaggle and upload it yourself.'**
  String get tryOnKaggleUrlUnavailable;

  /// No description provided for @camera.
  ///
  /// In en, this message translates to:
  /// **'Camera'**
  String get camera;

  /// No description provided for @gallery.
  ///
  /// In en, this message translates to:
  /// **'Gallery'**
  String get gallery;

  /// No description provided for @itemSaved.
  ///
  /// In en, this message translates to:
  /// **'Saved to your wardrobe'**
  String get itemSaved;

  /// No description provided for @demoLinenShirt.
  ///
  /// In en, this message translates to:
  /// **'Linen shirt'**
  String get demoLinenShirt;

  /// No description provided for @demoEverydayTee.
  ///
  /// In en, this message translates to:
  /// **'Everyday tee'**
  String get demoEverydayTee;

  /// No description provided for @demoRelaxedBlazer.
  ///
  /// In en, this message translates to:
  /// **'Relaxed blazer'**
  String get demoRelaxedBlazer;

  /// No description provided for @demoWideLegTrousers.
  ///
  /// In en, this message translates to:
  /// **'Wide-leg trousers'**
  String get demoWideLegTrousers;

  /// No description provided for @demoStraightJeans.
  ///
  /// In en, this message translates to:
  /// **'Straight jeans'**
  String get demoStraightJeans;

  /// No description provided for @demoSoftKnitDress.
  ///
  /// In en, this message translates to:
  /// **'Soft knit dress'**
  String get demoSoftKnitDress;

  /// No description provided for @demoClassicSneakers.
  ///
  /// In en, this message translates to:
  /// **'Classic sneakers'**
  String get demoClassicSneakers;

  /// No description provided for @demoLeatherLoafers.
  ///
  /// In en, this message translates to:
  /// **'Leather loafers'**
  String get demoLeatherLoafers;

  /// No description provided for @demoCrossbodyBag.
  ///
  /// In en, this message translates to:
  /// **'Crossbody bag'**
  String get demoCrossbodyBag;

  /// No description provided for @demoLightTrench.
  ///
  /// In en, this message translates to:
  /// **'Light trench'**
  String get demoLightTrench;

  /// No description provided for @demoEverydayScarf.
  ///
  /// In en, this message translates to:
  /// **'Everyday scarf'**
  String get demoEverydayScarf;

  /// No description provided for @demoStripedShirt.
  ///
  /// In en, this message translates to:
  /// **'Striped shirt'**
  String get demoStripedShirt;

  /// No description provided for @viewCloset.
  ///
  /// In en, this message translates to:
  /// **'View wardrobe'**
  String get viewCloset;

  /// No description provided for @outfitPreview.
  ///
  /// In en, this message translates to:
  /// **'Outfit preview'**
  String get outfitPreview;

  /// No description provided for @onboardingIntro.
  ///
  /// In en, this message translates to:
  /// **'Your style, all in one place'**
  String get onboardingIntro;

  /// No description provided for @purchasePrice.
  ///
  /// In en, this message translates to:
  /// **'Purchase price'**
  String get purchasePrice;

  /// No description provided for @useLocation.
  ///
  /// In en, this message translates to:
  /// **'Use my location'**
  String get useLocation;

  /// No description provided for @share.
  ///
  /// In en, this message translates to:
  /// **'Share'**
  String get share;

  /// No description provided for @moveCategory.
  ///
  /// In en, this message translates to:
  /// **'Move category'**
  String get moveCategory;

  /// No description provided for @leastWorn.
  ///
  /// In en, this message translates to:
  /// **'Least worn'**
  String get leastWorn;

  /// No description provided for @notificationRationale.
  ///
  /// In en, this message translates to:
  /// **'Allow notifications to receive a reminder the evening before your planned outfit.'**
  String get notificationRationale;

  /// No description provided for @reminderNotSet.
  ///
  /// In en, this message translates to:
  /// **'The outfit was saved, but no reminder was scheduled.'**
  String get reminderNotSet;

  /// No description provided for @back.
  ///
  /// In en, this message translates to:
  /// **'Back'**
  String get back;

  /// No description provided for @authWelcomeTitle.
  ///
  /// In en, this message translates to:
  /// **'Welcome back'**
  String get authWelcomeTitle;

  /// No description provided for @authCreateWelcomeTitle.
  ///
  /// In en, this message translates to:
  /// **'Create your Dolabi account'**
  String get authCreateWelcomeTitle;

  /// No description provided for @authCreateWelcomeSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Set up your account to get started with your wardrobe.'**
  String get authCreateWelcomeSubtitle;

  /// No description provided for @authWelcomeSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Sign in to your account to continue.'**
  String get authWelcomeSubtitle;

  /// No description provided for @authCreateAccount.
  ///
  /// In en, this message translates to:
  /// **'Create account'**
  String get authCreateAccount;

  /// No description provided for @authSignIn.
  ///
  /// In en, this message translates to:
  /// **'Sign in'**
  String get authSignIn;

  /// No description provided for @authEmail.
  ///
  /// In en, this message translates to:
  /// **'Email'**
  String get authEmail;

  /// No description provided for @authPassword.
  ///
  /// In en, this message translates to:
  /// **'Password'**
  String get authPassword;

  /// No description provided for @authName.
  ///
  /// In en, this message translates to:
  /// **'Name'**
  String get authName;

  /// No description provided for @authHaveAccount.
  ///
  /// In en, this message translates to:
  /// **'Already have an account? Sign in'**
  String get authHaveAccount;

  /// No description provided for @authNeedAccount.
  ///
  /// In en, this message translates to:
  /// **'New to Dolabi? Create an account'**
  String get authNeedAccount;

  /// No description provided for @authForgotPassword.
  ///
  /// In en, this message translates to:
  /// **'Forgot password?'**
  String get authForgotPassword;

  /// No description provided for @authEnterEmailForReset.
  ///
  /// In en, this message translates to:
  /// **'Enter your email address first.'**
  String get authEnterEmailForReset;

  /// No description provided for @authResetEmailSent.
  ///
  /// In en, this message translates to:
  /// **'Password reset email sent.'**
  String get authResetEmailSent;

  /// No description provided for @authEnterName.
  ///
  /// In en, this message translates to:
  /// **'Enter your name.'**
  String get authEnterName;

  /// No description provided for @authEnterEmail.
  ///
  /// In en, this message translates to:
  /// **'Enter your email address.'**
  String get authEnterEmail;

  /// No description provided for @authInvalidEmail.
  ///
  /// In en, this message translates to:
  /// **'Enter a valid email address.'**
  String get authInvalidEmail;

  /// No description provided for @authEnterPassword.
  ///
  /// In en, this message translates to:
  /// **'Enter your password.'**
  String get authEnterPassword;

  /// No description provided for @authWeakPassword.
  ///
  /// In en, this message translates to:
  /// **'Use a password with at least 6 characters.'**
  String get authWeakPassword;

  /// No description provided for @authEmailAlreadyInUse.
  ///
  /// In en, this message translates to:
  /// **'An account already exists for this email.'**
  String get authEmailAlreadyInUse;

  /// No description provided for @authInvalidCredentials.
  ///
  /// In en, this message translates to:
  /// **'The email or password is incorrect.'**
  String get authInvalidCredentials;

  /// No description provided for @authTooManyRequests.
  ///
  /// In en, this message translates to:
  /// **'Too many attempts. Please wait and try again.'**
  String get authTooManyRequests;

  /// No description provided for @authNetworkError.
  ///
  /// In en, this message translates to:
  /// **'Check your internet connection and try again.'**
  String get authNetworkError;

  /// No description provided for @authUnknownError.
  ///
  /// In en, this message translates to:
  /// **'We couldn\'t sign you in. Please try again.'**
  String get authUnknownError;

  /// No description provided for @authRateLimited.
  ///
  /// In en, this message translates to:
  /// **'Too many attempts. Wait a few minutes, then try once.'**
  String get authRateLimited;

  /// No description provided for @authServiceUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Email accounts are not connected yet. You can continue on this device.'**
  String get authServiceUnavailable;

  /// No description provided for @authContinueLocal.
  ///
  /// In en, this message translates to:
  /// **'Continue without an account'**
  String get authContinueLocal;

  /// No description provided for @authCheckEmail.
  ///
  /// In en, this message translates to:
  /// **'Check your email to confirm your account, then sign in.'**
  String get authCheckEmail;

  /// No description provided for @authEmailNotConfirmed.
  ///
  /// In en, this message translates to:
  /// **'Confirm your email from the message we sent, then sign in.'**
  String get authEmailNotConfirmed;

  /// No description provided for @authLocalDataNotice.
  ///
  /// In en, this message translates to:
  /// **'Your wardrobe stays on this device. It is not synced to your account or other devices.'**
  String get authLocalDataNotice;

  /// No description provided for @authLocalAccountDataNotice.
  ///
  /// In en, this message translates to:
  /// **'Each account on this device has a separate wardrobe. Signing out keeps this account\'s data here.'**
  String get authLocalAccountDataNotice;

  /// No description provided for @authShowPassword.
  ///
  /// In en, this message translates to:
  /// **'Show password'**
  String get authShowPassword;

  /// No description provided for @authHidePassword.
  ///
  /// In en, this message translates to:
  /// **'Hide password'**
  String get authHidePassword;

  /// No description provided for @accountSignedIn.
  ///
  /// In en, this message translates to:
  /// **'Signed in account'**
  String get accountSignedIn;

  /// No description provided for @accountSignOut.
  ///
  /// In en, this message translates to:
  /// **'Sign out'**
  String get accountSignOut;

  /// No description provided for @authSignOutConfirm.
  ///
  /// In en, this message translates to:
  /// **'Sign out? This account\'s data stays on this device and will be available when you sign back in.'**
  String get authSignOutConfirm;

  /// No description provided for @accountDelete.
  ///
  /// In en, this message translates to:
  /// **'Delete account'**
  String get accountDelete;

  /// No description provided for @accountDeleteTitle.
  ///
  /// In en, this message translates to:
  /// **'Delete account permanently?'**
  String get accountDeleteTitle;

  /// No description provided for @accountDeleteWarning.
  ///
  /// In en, this message translates to:
  /// **'This permanently deletes your account, cloud wardrobe, outfits, plans, photos, and account data on this device. This cannot be undone.'**
  String get accountDeleteWarning;

  /// No description provided for @accountDeletePasswordTitle.
  ///
  /// In en, this message translates to:
  /// **'Verify your password'**
  String get accountDeletePasswordTitle;

  /// No description provided for @accountDeleteInProgress.
  ///
  /// In en, this message translates to:
  /// **'Deleting account...'**
  String get accountDeleteInProgress;

  /// No description provided for @accountDeleteSuccess.
  ///
  /// In en, this message translates to:
  /// **'Your account and its data were deleted.'**
  String get accountDeleteSuccess;

  /// No description provided for @accountDeleteFailed.
  ///
  /// In en, this message translates to:
  /// **'We couldn\'t complete account deletion. Your account may still be active. Please try again.'**
  String get accountDeleteFailed;

  /// No description provided for @accountDeletePartialFailure.
  ///
  /// In en, this message translates to:
  /// **'Your account was deleted, but some local files or reminders could not be removed from this device. Contact support.'**
  String get accountDeletePartialFailure;

  /// No description provided for @tryOnChooseTemporaryPhoto.
  ///
  /// In en, this message translates to:
  /// **'Choose a temporary photo'**
  String get tryOnChooseTemporaryPhoto;

  /// No description provided for @tryOnRemoteSubmit.
  ///
  /// In en, this message translates to:
  /// **'Try on with Dolabi GPU'**
  String get tryOnRemoteSubmit;

  /// No description provided for @tryOnRemoteConsentTitle.
  ///
  /// In en, this message translates to:
  /// **'Process this photo with Dolabi?'**
  String get tryOnRemoteConsentTitle;

  /// No description provided for @tryOnRemoteConsentMessage.
  ///
  /// In en, this message translates to:
  /// **'Your person photo and selected garment will be uploaded to Dolabi\'s private backend and processed by its configured GPU provider. The temporary person photo is deleted after processing; an unsaved result expires after 30 days. Continue only if you consent.'**
  String get tryOnRemoteConsentMessage;

  /// No description provided for @tryOnRemoteUploading.
  ///
  /// In en, this message translates to:
  /// **'Uploading your temporary photo securely…'**
  String get tryOnRemoteUploading;

  /// No description provided for @tryOnRemoteQueued.
  ///
  /// In en, this message translates to:
  /// **'Your try-on is queued.'**
  String get tryOnRemoteQueued;

  /// No description provided for @tryOnRemoteProcessing.
  ///
  /// In en, this message translates to:
  /// **'CatVTON is processing your try-on.'**
  String get tryOnRemoteProcessing;

  /// No description provided for @tryOnRemoteCompleted.
  ///
  /// In en, this message translates to:
  /// **'Your CatVTON result is ready.'**
  String get tryOnRemoteCompleted;

  /// No description provided for @tryOnRemoteFailed.
  ///
  /// In en, this message translates to:
  /// **'The try-on could not be completed. You can try again or use the manual Kaggle workflow.'**
  String get tryOnRemoteFailed;

  /// No description provided for @tryOnRemoteCancelled.
  ///
  /// In en, this message translates to:
  /// **'The try-on was cancelled.'**
  String get tryOnRemoteCancelled;

  /// No description provided for @tryOnRemoteExpired.
  ///
  /// In en, this message translates to:
  /// **'This try-on has expired.'**
  String get tryOnRemoteExpired;

  /// No description provided for @tryOnRemoteRetry.
  ///
  /// In en, this message translates to:
  /// **'Retry try-on'**
  String get tryOnRemoteRetry;

  /// No description provided for @tryOnRemoteDelete.
  ///
  /// In en, this message translates to:
  /// **'Delete remote try-on'**
  String get tryOnRemoteDelete;

  /// No description provided for @tryOnRemoteResume.
  ///
  /// In en, this message translates to:
  /// **'Open try-on'**
  String get tryOnRemoteResume;

  /// No description provided for @tryOnRemoteSave.
  ///
  /// In en, this message translates to:
  /// **'Save result on this device'**
  String get tryOnRemoteSave;

  /// No description provided for @tryOnRemoteSyncRequired.
  ///
  /// In en, this message translates to:
  /// **'Sync this wardrobe item to your account before using Dolabi GPU try-on.'**
  String get tryOnRemoteSyncRequired;

  /// No description provided for @tryOnRemoteUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Dolabi GPU try-on is not available. You can use the manual Kaggle workflow.'**
  String get tryOnRemoteUnavailable;

  /// No description provided for @tryOnRemoteNetworkError.
  ///
  /// In en, this message translates to:
  /// **'A network error interrupted the try-on. Your request can be resumed safely.'**
  String get tryOnRemoteNetworkError;

  /// No description provided for @tryOnRemoteAccountChanged.
  ///
  /// In en, this message translates to:
  /// **'Your account changed. The previous account\'s try-on was cleared.'**
  String get tryOnRemoteAccountChanged;

  /// No description provided for @tryOnRemoteNeedTemporaryPhoto.
  ///
  /// In en, this message translates to:
  /// **'Choose a temporary photo for backend processing. Your profile photo will not be changed.'**
  String get tryOnRemoteNeedTemporaryPhoto;

  /// No description provided for @tryOnRemoteSaveSyncFailed.
  ///
  /// In en, this message translates to:
  /// **'The result was saved on this device, but server retention could not be updated. The remote copy may expire.'**
  String get tryOnRemoteSaveSyncFailed;
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['ar', 'en'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'ar':
      return AppLocalizationsAr();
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
