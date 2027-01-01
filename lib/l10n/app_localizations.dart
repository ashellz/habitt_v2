import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'app_localizations_bs.dart';
import 'app_localizations_de.dart';
import 'app_localizations_en.dart';
import 'app_localizations_es.dart';
import 'app_localizations_fr.dart';
import 'app_localizations_hi.dart';
import 'app_localizations_it.dart';
import 'app_localizations_pt.dart';
import 'app_localizations_tr.dart';
import 'app_localizations_zh.dart';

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
  /// GlobalMaterialLocalizations.delegates.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
        delegate,
        ...GlobalMaterialLocalizations.delegates,
      ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[
    Locale('bs'),
    Locale('de'),
    Locale('en'),
    Locale('es'),
    Locale('fr'),
    Locale('hi'),
    Locale('it'),
    Locale('pt'),
    Locale('tr'),
    Locale('zh'),
  ];

  /// No description provided for @accentColor.
  ///
  /// In en, this message translates to:
  /// **'Accent Color'**
  String get accentColor;

  /// No description provided for @add.
  ///
  /// In en, this message translates to:
  /// **'Add'**
  String get add;

  /// No description provided for @addANewAmountLabelYouCanReuseLater.
  ///
  /// In en, this message translates to:
  /// **'Add a new amount label you can reuse later.'**
  String get addANewAmountLabelYouCanReuseLater;

  /// No description provided for @addANotification.
  ///
  /// In en, this message translates to:
  /// **'Add a notification'**
  String get addANotification;

  /// No description provided for @addHabit.
  ///
  /// In en, this message translates to:
  /// **'Add Habit'**
  String get addHabit;

  /// No description provided for @addMoreOptions.
  ///
  /// In en, this message translates to:
  /// **'Add more options'**
  String get addMoreOptions;

  /// No description provided for @afternoon.
  ///
  /// In en, this message translates to:
  /// **'Afternoon'**
  String get afternoon;

  /// No description provided for @all.
  ///
  /// In en, this message translates to:
  /// **'All'**
  String get all;

  /// No description provided for @allChangesYouMadeWillBeDiscarded.
  ///
  /// In en, this message translates to:
  /// **'All changes you made will be discarded.'**
  String get allChangesYouMadeWillBeDiscarded;

  /// No description provided for @allChangesYouveMadeNowWillBeReset.
  ///
  /// In en, this message translates to:
  /// **'All changes you\'ve made now will be reset.'**
  String get allChangesYouveMadeNowWillBeReset;

  /// No description provided for @habitConfigDiscardDesc.
  ///
  /// In en, this message translates to:
  /// **'All habit configuration you have done will be discarded.'**
  String get habitConfigDiscardDesc;

  /// No description provided for @amount.
  ///
  /// In en, this message translates to:
  /// **'Amount'**
  String get amount;

  /// No description provided for @amountName.
  ///
  /// In en, this message translates to:
  /// **'Amount name'**
  String get amountName;

  /// No description provided for @anyTime.
  ///
  /// In en, this message translates to:
  /// **'Any time'**
  String get anyTime;

  /// No description provided for @deleteHabitDesc.
  ///
  /// In en, this message translates to:
  /// **'Are you sure you want to delete this habit?'**
  String get deleteHabitDesc;

  /// No description provided for @optOutOfBackup.
  ///
  /// In en, this message translates to:
  /// **'Opt out of Backup?'**
  String get optOutOfBackup;

  /// No description provided for @backupData.
  ///
  /// In en, this message translates to:
  /// **'Backup Data'**
  String get backupData;

  /// No description provided for @backupDataDownloadedFromCloud.
  ///
  /// In en, this message translates to:
  /// **'Backup data downloaded from cloud.'**
  String get backupDataDownloadedFromCloud;

  /// No description provided for @backupDataFailedToDownloadFromCloud.
  ///
  /// In en, this message translates to:
  /// **'Backup data failed to download from cloud.'**
  String get backupDataFailedToDownloadFromCloud;

  /// No description provided for @backupPassphrase.
  ///
  /// In en, this message translates to:
  /// **'Backup Passphrase'**
  String get backupPassphrase;

  /// No description provided for @calendar.
  ///
  /// In en, this message translates to:
  /// **'Calendar'**
  String get calendar;

  /// No description provided for @cancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get cancel;

  /// No description provided for @changeAColorThemeForYourInterface.
  ///
  /// In en, this message translates to:
  /// **'Change a color theme for your interface'**
  String get changeAColorThemeForYourInterface;

  /// No description provided for @changesSaved.
  ///
  /// In en, this message translates to:
  /// **'Changes saved!'**
  String get changesSaved;

  /// No description provided for @chooseHowColorfulTheUiShouldBe.
  ///
  /// In en, this message translates to:
  /// **'Choose how colorful the UI should be'**
  String get chooseHowColorfulTheUiShouldBe;

  /// No description provided for @clear.
  ///
  /// In en, this message translates to:
  /// **'Clear'**
  String get clear;

  /// No description provided for @clearSelectedDays.
  ///
  /// In en, this message translates to:
  /// **'Clear selected days'**
  String get clearSelectedDays;

  /// No description provided for @colorfulInterface.
  ///
  /// In en, this message translates to:
  /// **'Colorful Interface'**
  String get colorfulInterface;

  /// No description provided for @complete.
  ///
  /// In en, this message translates to:
  /// **'Complete'**
  String get complete;

  /// No description provided for @completed.
  ///
  /// In en, this message translates to:
  /// **'Completed'**
  String get completed;

  /// No description provided for @completedHabitFoundHabitscompletedTotal.
  ///
  /// In en, this message translates to:
  /// **'Completed habit found, {habitsCompleted} total'**
  String completedHabitFoundHabitscompletedTotal(Object habitsCompleted);

  /// No description provided for @completedHabits.
  ///
  /// In en, this message translates to:
  /// **'Completed habits: '**
  String get completedHabits;

  /// No description provided for @confirm.
  ///
  /// In en, this message translates to:
  /// **'Confirm'**
  String get confirm;

  /// No description provided for @confirmDeletion.
  ///
  /// In en, this message translates to:
  /// **'Confirm Deletion'**
  String get confirmDeletion;

  /// No description provided for @connectToGoogle.
  ///
  /// In en, this message translates to:
  /// **'Connect to Google'**
  String get connectToGoogle;

  /// No description provided for @controlWhenAndHowYouGetNotifiedAboutYourHabits.
  ///
  /// In en, this message translates to:
  /// **'Control when and how you get notified about your habits.'**
  String get controlWhenAndHowYouGetNotifiedAboutYourHabits;

  /// No description provided for @createAmountLabel.
  ///
  /// In en, this message translates to:
  /// **'Create amount label'**
  String get createAmountLabel;

  /// No description provided for @custom.
  ///
  /// In en, this message translates to:
  /// **'Custom'**
  String get custom;

  /// No description provided for @daily.
  ///
  /// In en, this message translates to:
  /// **'Daily'**
  String get daily;

  /// No description provided for @darkMode.
  ///
  /// In en, this message translates to:
  /// **'Dark Mode'**
  String get darkMode;

  /// No description provided for @dateJoinedIsNull.
  ///
  /// In en, this message translates to:
  /// **'Date joined is null'**
  String get dateJoinedIsNull;

  /// No description provided for @datejoined.
  ///
  /// In en, this message translates to:
  /// **'dateJoined'**
  String get datejoined;

  /// No description provided for @dayEntryIsNull.
  ///
  /// In en, this message translates to:
  /// **'Day entry is null'**
  String get dayEntryIsNull;

  /// No description provided for @decrementingHabitAmount.
  ///
  /// In en, this message translates to:
  /// **'Decrementing habit amount'**
  String get decrementingHabitAmount;

  /// No description provided for @defaultlabel.
  ///
  /// In en, this message translates to:
  /// **', defaultLabel: '**
  String get defaultlabel;

  /// No description provided for @delete.
  ///
  /// In en, this message translates to:
  /// **'Delete'**
  String get delete;

  /// No description provided for @deleteLabel.
  ///
  /// In en, this message translates to:
  /// **'Delete \'{label}\'?'**
  String deleteLabel(Object label);

  /// No description provided for @deleteNotification.
  ///
  /// In en, this message translates to:
  /// **'Delete notification?'**
  String get deleteNotification;

  /// No description provided for @discard.
  ///
  /// In en, this message translates to:
  /// **'Discard'**
  String get discard;

  /// No description provided for @discardChanges.
  ///
  /// In en, this message translates to:
  /// **'Discard changes?'**
  String get discardChanges;

  /// No description provided for @done.
  ///
  /// In en, this message translates to:
  /// **'Done'**
  String get done;

  /// No description provided for @driveApiReturnedNullFilesList.
  ///
  /// In en, this message translates to:
  /// **'Drive API returned null files list'**
  String get driveApiReturnedNullFilesList;

  /// No description provided for @duration.
  ///
  /// In en, this message translates to:
  /// **'Duration'**
  String get duration;

  /// No description provided for @edit.
  ///
  /// In en, this message translates to:
  /// **'Edit'**
  String get edit;

  /// No description provided for @editHabit.
  ///
  /// In en, this message translates to:
  /// **'Edit Habit'**
  String get editHabit;

  /// No description provided for @editProfile.
  ///
  /// In en, this message translates to:
  /// **'Edit profile'**
  String get editProfile;

  /// No description provided for @enable.
  ///
  /// In en, this message translates to:
  /// **'Enable'**
  String get enable;

  /// No description provided for @endTime.
  ///
  /// In en, this message translates to:
  /// **'End time'**
  String get endTime;

  /// No description provided for @enterHabitNameToConfirmDeletion.
  ///
  /// In en, this message translates to:
  /// **'Enter \'{habitName}\' to confirm deletion'**
  String enterHabitNameToConfirmDeletion(Object habitName);

  /// No description provided for @enterPassphrase.
  ///
  /// In en, this message translates to:
  /// **'Enter Passphrase'**
  String get enterPassphrase;

  /// No description provided for @enterYourAmount.
  ///
  /// In en, this message translates to:
  /// **'Enter your amount'**
  String get enterYourAmount;

  /// No description provided for @enterYourDuration.
  ///
  /// In en, this message translates to:
  /// **'Enter your duration'**
  String get enterYourDuration;

  /// No description provided for @enterYourExistingBackupPassphraseToAccessYourData.
  ///
  /// In en, this message translates to:
  /// **'Enter your existing backup passphrase to access your data.'**
  String get enterYourExistingBackupPassphraseToAccessYourData;

  /// No description provided for @evening.
  ///
  /// In en, this message translates to:
  /// **'Evening'**
  String get evening;

  /// No description provided for @exit.
  ///
  /// In en, this message translates to:
  /// **'Exit'**
  String get exit;

  /// No description provided for @exitWithoutSaving.
  ///
  /// In en, this message translates to:
  /// **'Exit without saving?'**
  String get exitWithoutSaving;

  /// No description provided for @fetchOffers.
  ///
  /// In en, this message translates to:
  /// **'Fetch Offers'**
  String get fetchOffers;

  /// No description provided for @fri.
  ///
  /// In en, this message translates to:
  /// **'Fri'**
  String get fri;

  /// No description provided for @from.
  ///
  /// In en, this message translates to:
  /// **'From'**
  String get from;

  /// No description provided for @getRemindedAboutYourHabit.
  ///
  /// In en, this message translates to:
  /// **'Get reminded about your habit'**
  String get getRemindedAboutYourHabit;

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

  /// No description provided for @goodMorning.
  ///
  /// In en, this message translates to:
  /// **'Good morning'**
  String get goodMorning;

  /// No description provided for @morning.
  ///
  /// In en, this message translates to:
  /// **'Morning'**
  String get morning;

  /// No description provided for @goodMorningTimeToCheckYourHabits.
  ///
  /// In en, this message translates to:
  /// **'Good morning! Time to check your habits'**
  String get goodMorningTimeToCheckYourHabits;

  /// No description provided for @goodToSeeYou.
  ///
  /// In en, this message translates to:
  /// **'Good to see you'**
  String get goodToSeeYou;

  /// No description provided for @guest.
  ///
  /// In en, this message translates to:
  /// **'Guest'**
  String get guest;

  /// No description provided for @habit.
  ///
  /// In en, this message translates to:
  /// **'habit'**
  String get habit;

  /// No description provided for @habitAdded.
  ///
  /// In en, this message translates to:
  /// **'Habit added!'**
  String get habitAdded;

  /// No description provided for @habitDeleted.
  ///
  /// In en, this message translates to:
  /// **'Habit deleted!'**
  String get habitDeleted;

  /// No description provided for @habitIsNotInABoxSkippingSave.
  ///
  /// In en, this message translates to:
  /// **'Habit is not in a box, skipping save()'**
  String get habitIsNotInABoxSkippingSave;

  /// No description provided for @habitName.
  ///
  /// In en, this message translates to:
  /// **'Habit Name'**
  String get habitName;

  /// No description provided for @habitNotFoundInDayEntry.
  ///
  /// In en, this message translates to:
  /// **'Habit not found in day entry'**
  String get habitNotFoundInDayEntry;

  /// No description provided for @habits.
  ///
  /// In en, this message translates to:
  /// **'habits'**
  String get habits;

  /// No description provided for @hello.
  ///
  /// In en, this message translates to:
  /// **'Hello'**
  String get hello;

  /// No description provided for @helloThere.
  ///
  /// In en, this message translates to:
  /// **'Hello there'**
  String get helloThere;

  /// No description provided for @hi.
  ///
  /// In en, this message translates to:
  /// **'Hi'**
  String get hi;

  /// No description provided for @hiThere.
  ///
  /// In en, this message translates to:
  /// **'Hi there'**
  String get hiThere;

  /// No description provided for @home.
  ///
  /// In en, this message translates to:
  /// **'Home'**
  String get home;

  /// No description provided for @hours.
  ///
  /// In en, this message translates to:
  /// **'Hours'**
  String get hours;

  /// No description provided for @howAreYou.
  ///
  /// In en, this message translates to:
  /// **'How are you'**
  String get howAreYou;

  /// No description provided for @howLongWillThisHabitTake.
  ///
  /// In en, this message translates to:
  /// **'How long will this habit take?'**
  String get howLongWillThisHabitTake;

  /// No description provided for @howMuchDidYouCompleteToday.
  ///
  /// In en, this message translates to:
  /// **'How much did you complete today?'**
  String get howMuchDidYouCompleteToday;

  /// No description provided for @howMuchTimeDidYouSpendOnThisHabitToday.
  ///
  /// In en, this message translates to:
  /// **'How much time did you spend on this habit today?'**
  String get howMuchTimeDidYouSpendOnThisHabitToday;

  /// No description provided for @howOftenWouldYouLikeToDoThisHabit.
  ///
  /// In en, this message translates to:
  /// **'How often would you like to do this habit?'**
  String get howOftenWouldYouLikeToDoThisHabit;

  /// No description provided for @ifCheckedHabitWontCountForThePerfectDaysStreak.
  ///
  /// In en, this message translates to:
  /// **'If checked, habit won\'t count for the \'Perfect days streak\'.'**
  String get ifCheckedHabitWontCountForThePerfectDaysStreak;

  /// No description provided for @incorrectPassphrase.
  ///
  /// In en, this message translates to:
  /// **'Incorrect passphrase.'**
  String get incorrectPassphrase;

  /// No description provided for @initialProgressValuesLoadedForAllDays.
  ///
  /// In en, this message translates to:
  /// **'Initial progress values loaded for all days'**
  String get initialProgressValuesLoadedForAllDays;

  /// No description provided for @insightStrengthApplyDecrease.
  ///
  /// In en, this message translates to:
  /// **'Apply decrease'**
  String get insightStrengthApplyDecrease;

  /// No description provided for @insightStrengthApplyIncrease.
  ///
  /// In en, this message translates to:
  /// **'Apply increase'**
  String get insightStrengthApplyIncrease;

  /// No description provided for @insightStrengthIncreaseBrushTeeth.
  ///
  /// In en, this message translates to:
  /// **'You are doing great with brushing your teeth. Strength is stable at {strength}%. Recommended target: {fromValue} -> {toValue} to keep growing.|Great consistency on brushing your teeth. Strength is stable at {strength}%. Increase your target from {fromValue} to {toValue} and keep momentum high.|Brushing your teeth is going strong. Strength is stable at {strength}%. Recommended target: {fromValue} -> {toValue} for the next level.|You are reliably showing up with brushing your teeth. Strength is stable at {strength}%. Move from {fromValue} to {toValue} to keep improving.|Excellent rhythm on brushing your teeth. Strength is stable at {strength}%. Recommended target: {fromValue} -> {toValue} to continue progress.'**
  String insightStrengthIncreaseBrushTeeth(
    Object strength,
    Object fromValue,
    Object toValue,
  );

  /// No description provided for @insightStrengthIncreaseDrinkWater.
  ///
  /// In en, this message translates to:
  /// **'You are doing great with drinking enough water. Strength is stable at {strength}%. Recommended target: {fromValue} -> {toValue} to keep growing.|Great consistency on drinking enough water. Strength is stable at {strength}%. Increase your target from {fromValue} to {toValue} and keep momentum high.|Drinking enough water is going strong. Strength is stable at {strength}%. Recommended target: {fromValue} -> {toValue} for the next level.|You are reliably showing up with drinking enough water. Strength is stable at {strength}%. Move from {fromValue} to {toValue} to keep improving.|Excellent rhythm on drinking enough water. Strength is stable at {strength}%. Recommended target: {fromValue} -> {toValue} to continue progress.'**
  String insightStrengthIncreaseDrinkWater(
    Object strength,
    Object fromValue,
    Object toValue,
  );

  /// No description provided for @insightStrengthIncreaseGeneric.
  ///
  /// In en, this message translates to:
  /// **'Your consistency is strong. Strength is stable at {strength}%. Recommended target: {fromValue} -> {toValue} to keep growing.|You are handling this habit well. Strength is stable at {strength}%. Push the target from {fromValue} to {toValue} for more growth.|Momentum is solid here. Strength is stable at {strength}%. Recommended target: {fromValue} -> {toValue} to level up.|You built a reliable baseline. Strength is stable at {strength}%. Move from {fromValue} to {toValue} and keep improving.|Great consistency lately. Strength is stable at {strength}%. Recommended target: {fromValue} -> {toValue} to keep your progress rising.'**
  String insightStrengthIncreaseGeneric(
    Object strength,
    Object fromValue,
    Object toValue,
  );

  /// No description provided for @insightStrengthIncreaseGoToBedEarly.
  ///
  /// In en, this message translates to:
  /// **'You are doing great with going to bed early. Strength is stable at {strength}%. Recommended target: {fromValue} -> {toValue} to keep growing.|Great consistency on going to bed early. Strength is stable at {strength}%. Increase your target from {fromValue} to {toValue} and keep momentum high.|Going to bed early is going strong. Strength is stable at {strength}%. Recommended target: {fromValue} -> {toValue} for the next level.|You are reliably showing up with going to bed early. Strength is stable at {strength}%. Move from {fromValue} to {toValue} to keep improving.|Excellent rhythm on going to bed early. Strength is stable at {strength}%. Recommended target: {fromValue} -> {toValue} to continue progress.'**
  String insightStrengthIncreaseGoToBedEarly(
    Object strength,
    Object fromValue,
    Object toValue,
  );

  /// No description provided for @insightStrengthIncreaseGym.
  ///
  /// In en, this message translates to:
  /// **'You are doing great with your gym routine. Strength is stable at {strength}%. Recommended target: {fromValue} -> {toValue} to keep growing.|Great consistency on your gym routine. Strength is stable at {strength}%. Increase your target from {fromValue} to {toValue} and keep momentum high.|Your gym routine is strong right now. Strength is stable at {strength}%. Recommended target: {fromValue} -> {toValue} for the next level.|You are reliably showing up for your gym routine. Strength is stable at {strength}%. Move from {fromValue} to {toValue} to keep improving.|Excellent rhythm on your gym routine. Strength is stable at {strength}%. Recommended target: {fromValue} -> {toValue} to continue progress.'**
  String insightStrengthIncreaseGym(
    Object strength,
    Object fromValue,
    Object toValue,
  );

  /// No description provided for @insightStrengthIncreaseNutrition.
  ///
  /// In en, this message translates to:
  /// **'You are doing great with your nutrition plan. Strength is stable at {strength}%. Recommended target: {fromValue} -> {toValue} to keep growing.|Great consistency on your nutrition plan. Strength is stable at {strength}%. Increase your target from {fromValue} to {toValue} and keep momentum high.|Your nutrition plan is going strong. Strength is stable at {strength}%. Recommended target: {fromValue} -> {toValue} for the next level.|You are reliably showing up for your nutrition plan. Strength is stable at {strength}%. Move from {fromValue} to {toValue} to keep improving.|Excellent rhythm on your nutrition plan. Strength is stable at {strength}%. Recommended target: {fromValue} -> {toValue} to continue progress.'**
  String insightStrengthIncreaseNutrition(
    Object strength,
    Object fromValue,
    Object toValue,
  );

  /// No description provided for @insightStrengthIncreasePraying.
  ///
  /// In en, this message translates to:
  /// **'You are doing great with praying consistently. Strength is stable at {strength}%. Recommended target: {fromValue} -> {toValue} to keep growing.|Great consistency on praying consistently. Strength is stable at {strength}%. Increase your target from {fromValue} to {toValue} and keep momentum high.|Praying consistently is going strong. Strength is stable at {strength}%. Recommended target: {fromValue} -> {toValue} for the next level.|You are reliably showing up with praying consistently. Strength is stable at {strength}%. Move from {fromValue} to {toValue} to keep improving.|Excellent rhythm on praying consistently. Strength is stable at {strength}%. Recommended target: {fromValue} -> {toValue} to continue progress.'**
  String insightStrengthIncreasePraying(
    Object strength,
    Object fromValue,
    Object toValue,
  );

  /// No description provided for @insightStrengthIncreaseProductivitySession.
  ///
  /// In en, this message translates to:
  /// **'You are doing great with your productivity sessions. Strength is stable at {strength}%. Recommended target: {fromValue} -> {toValue} to keep growing.|Great consistency on your productivity sessions. Strength is stable at {strength}%. Increase your target from {fromValue} to {toValue} and keep momentum high.|Your productivity sessions are going strong. Strength is stable at {strength}%. Recommended target: {fromValue} -> {toValue} for the next level.|You are reliably showing up for your productivity sessions. Strength is stable at {strength}%. Move from {fromValue} to {toValue} to keep improving.|Excellent rhythm on your productivity sessions. Strength is stable at {strength}%. Recommended target: {fromValue} -> {toValue} to continue progress.'**
  String insightStrengthIncreaseProductivitySession(
    Object strength,
    Object fromValue,
    Object toValue,
  );

  /// No description provided for @insightStrengthIncreaseRead.
  ///
  /// In en, this message translates to:
  /// **'You are doing great with your reading habit. Strength is stable at {strength}%. Recommended target: {fromValue} -> {toValue} to keep growing.|Great consistency on your reading habit. Strength is stable at {strength}%. Increase your target from {fromValue} to {toValue} and keep momentum high.|Your reading habit is strong right now. Strength is stable at {strength}%. Recommended target: {fromValue} -> {toValue} for the next level.|You are reliably showing up for your reading habit. Strength is stable at {strength}%. Move from {fromValue} to {toValue} to keep improving.|Excellent rhythm on your reading habit. Strength is stable at {strength}%. Recommended target: {fromValue} -> {toValue} to continue progress.'**
  String insightStrengthIncreaseRead(
    Object strength,
    Object fromValue,
    Object toValue,
  );

  /// No description provided for @insightStrengthIncreaseResearch.
  ///
  /// In en, this message translates to:
  /// **'You are doing great with your research habit. Strength is stable at {strength}%. Recommended target: {fromValue} -> {toValue} to keep growing.|Great consistency on your research habit. Strength is stable at {strength}%. Increase your target from {fromValue} to {toValue} and keep momentum high.|Your research habit is strong right now. Strength is stable at {strength}%. Recommended target: {fromValue} -> {toValue} for the next level.|You are reliably showing up for your research habit. Strength is stable at {strength}%. Move from {fromValue} to {toValue} to keep improving.|Excellent rhythm on your research habit. Strength is stable at {strength}%. Recommended target: {fromValue} -> {toValue} to continue progress.'**
  String insightStrengthIncreaseResearch(
    Object strength,
    Object fromValue,
    Object toValue,
  );

  /// No description provided for @insightStrengthIncreaseRunning.
  ///
  /// In en, this message translates to:
  /// **'You are doing great with your running routine. Strength is stable at {strength}%. Recommended target: {fromValue} -> {toValue} to keep growing.|Great consistency on your running routine. Strength is stable at {strength}%. Increase your target from {fromValue} to {toValue} and keep momentum high.|Your running routine is strong right now. Strength is stable at {strength}%. Recommended target: {fromValue} -> {toValue} for the next level.|You are reliably showing up for your running routine. Strength is stable at {strength}%. Move from {fromValue} to {toValue} to keep improving.|Excellent rhythm on your running routine. Strength is stable at {strength}%. Recommended target: {fromValue} -> {toValue} to continue progress.'**
  String insightStrengthIncreaseRunning(
    Object strength,
    Object fromValue,
    Object toValue,
  );

  /// No description provided for @insightStrengthIncreaseShower.
  ///
  /// In en, this message translates to:
  /// **'You are doing great with taking your shower. Strength is stable at {strength}%. Recommended target: {fromValue} -> {toValue} to keep growing.|Great consistency on taking your shower. Strength is stable at {strength}%. Increase your target from {fromValue} to {toValue} and keep momentum high.|Taking your shower consistently is going strong. Strength is stable at {strength}%. Recommended target: {fromValue} -> {toValue} for the next level.|You are reliably showing up with taking your shower. Strength is stable at {strength}%. Move from {fromValue} to {toValue} to keep improving.|Excellent rhythm on taking your shower. Strength is stable at {strength}%. Recommended target: {fromValue} -> {toValue} to continue progress.'**
  String insightStrengthIncreaseShower(
    Object strength,
    Object fromValue,
    Object toValue,
  );

  /// No description provided for @insightStrengthIncreaseSkinCare.
  ///
  /// In en, this message translates to:
  /// **'You are doing great with your skin care routine. Strength is stable at {strength}%. Recommended target: {fromValue} -> {toValue} to keep growing.|Great consistency on your skin care routine. Strength is stable at {strength}%. Increase your target from {fromValue} to {toValue} and keep momentum high.|Your skin care routine is strong right now. Strength is stable at {strength}%. Recommended target: {fromValue} -> {toValue} for the next level.|You are reliably showing up for your skin care routine. Strength is stable at {strength}%. Move from {fromValue} to {toValue} to keep improving.|Excellent rhythm on your skin care routine. Strength is stable at {strength}%. Recommended target: {fromValue} -> {toValue} to continue progress.'**
  String insightStrengthIncreaseSkinCare(
    Object strength,
    Object fromValue,
    Object toValue,
  );

  /// No description provided for @insightStrengthIncreaseStudying.
  ///
  /// In en, this message translates to:
  /// **'You are doing great with your studying habit. Strength is stable at {strength}%. Recommended target: {fromValue} -> {toValue} to keep growing.|Great consistency on your studying habit. Strength is stable at {strength}%. Increase your target from {fromValue} to {toValue} and keep momentum high.|Your studying habit is strong right now. Strength is stable at {strength}%. Recommended target: {fromValue} -> {toValue} for the next level.|You are reliably showing up for your studying habit. Strength is stable at {strength}%. Move from {fromValue} to {toValue} to keep improving.|Excellent rhythm on your studying habit. Strength is stable at {strength}%. Recommended target: {fromValue} -> {toValue} to continue progress.'**
  String insightStrengthIncreaseStudying(
    Object strength,
    Object fromValue,
    Object toValue,
  );

  /// No description provided for @insightStrengthIncreaseTargetTitle.
  ///
  /// In en, this message translates to:
  /// **'Increase target for {habitName}'**
  String insightStrengthIncreaseTargetTitle(Object habitName);

  /// No description provided for @insightStrengthIncreaseWakeUpEarly.
  ///
  /// In en, this message translates to:
  /// **'You are doing great with waking up early. Strength is stable at {strength}%. Recommended target: {fromValue} -> {toValue} to keep growing.|Great consistency on waking up early. Strength is stable at {strength}%. Increase your target from {fromValue} to {toValue} and keep momentum high.|Waking up early is going strong. Strength is stable at {strength}%. Recommended target: {fromValue} -> {toValue} for the next level.|You are reliably showing up with waking up early. Strength is stable at {strength}%. Move from {fromValue} to {toValue} to keep improving.|Excellent rhythm on waking up early. Strength is stable at {strength}%. Recommended target: {fromValue} -> {toValue} to continue progress.'**
  String insightStrengthIncreaseWakeUpEarly(
    Object strength,
    Object fromValue,
    Object toValue,
  );

  /// No description provided for @insightStrengthIncreaseWalk.
  ///
  /// In en, this message translates to:
  /// **'You are doing great with your walking routine. Strength is stable at {strength}%. Recommended target: {fromValue} -> {toValue} to keep growing.|Great consistency on your walking routine. Strength is stable at {strength}%. Increase your target from {fromValue} to {toValue} and keep momentum high.|Your walking routine is strong right now. Strength is stable at {strength}%. Recommended target: {fromValue} -> {toValue} for the next level.|You are reliably showing up for your walking routine. Strength is stable at {strength}%. Move from {fromValue} to {toValue} to keep improving.|Excellent rhythm on your walking routine. Strength is stable at {strength}%. Recommended target: {fromValue} -> {toValue} to continue progress.'**
  String insightStrengthIncreaseWalk(
    Object strength,
    Object fromValue,
    Object toValue,
  );

  /// No description provided for @insightStrengthIncreaseWork.
  ///
  /// In en, this message translates to:
  /// **'You are doing great with your work habit. Strength is stable at {strength}%. Recommended target: {fromValue} -> {toValue} to keep growing.|Great consistency on your work habit. Strength is stable at {strength}%. Increase your target from {fromValue} to {toValue} and keep momentum high.|Your work habit is strong right now. Strength is stable at {strength}%. Recommended target: {fromValue} -> {toValue} for the next level.|You are reliably showing up for your work habit. Strength is stable at {strength}%. Move from {fromValue} to {toValue} to keep improving.|Excellent rhythm on your work habit. Strength is stable at {strength}%. Recommended target: {fromValue} -> {toValue} to continue progress.'**
  String insightStrengthIncreaseWork(
    Object strength,
    Object fromValue,
    Object toValue,
  );

  /// No description provided for @insightStrengthKeepPushingTitle.
  ///
  /// In en, this message translates to:
  /// **'Keep pushing \'{habitName}\''**
  String insightStrengthKeepPushingTitle(Object habitName);

  /// No description provided for @insightStrengthLowerTargetTitle.
  ///
  /// In en, this message translates to:
  /// **'Your target for \'{habitName}\' may be too high'**
  String insightStrengthLowerTargetTitle(Object habitName);

  /// No description provided for @insightStrengthStartSmallType1BrushTeeth.
  ///
  /// In en, this message translates to:
  /// **'Your brush your teeth habit is slipping. Do not let this routine fall off now.|You have been off track with brushing your teeth. Brush your teeth today and protect the habit.|Momentum on brushing your teeth is fading. Keep it alive by brushing your teeth today.|Do not let brushing your teeth become inconsistent. Lock in and brush them today.|You wanted to start brushing your teeth for a reason. Stay disciplined and keep it from slipping.'**
  String get insightStrengthStartSmallType1BrushTeeth;

  /// No description provided for @insightStrengthStartSmallType1DrinkWater.
  ///
  /// In en, this message translates to:
  /// **'Your drink water habit is slipping. Do not let this routine fall off now.|You have been off track with drinking enough water. Drink a glass of water today and protect the habit.|Momentum on drinking enough water is fading. Keep it alive by drinking your water today.|Do not let drinking enough water become inconsistent. Lock in and hydrate today.|You wanted to start drinking enough water for a reason. Stay disciplined and keep it from slipping.'**
  String get insightStrengthStartSmallType1DrinkWater;

  /// No description provided for @insightStrengthStartSmallType1Generic.
  ///
  /// In en, this message translates to:
  /// **'You added this habit for a reason. Do not let it slip now.|Momentum is fading on this habit. Show up today and keep it alive.|You are falling behind on this habit. Lock in and get your rep done.|Do not negotiate with laziness here. Protect this habit today.|You came too far to let this habit drift. Stay consistent today.'**
  String get insightStrengthStartSmallType1Generic;

  /// No description provided for @insightStrengthStartSmallType1GoToBedEarly.
  ///
  /// In en, this message translates to:
  /// **'Your go to bed early habit is slipping. Do not let this routine fall off now.|You have been off track with going to bed early. Set a bedtime alarm and get to bed on time tonight.|Momentum on going to bed early is fading. Keep it alive by getting to bed on time tonight.|Do not let going to bed early become inconsistent. Lock in and get to bed on time tonight.|You wanted to start going to bed early for a reason. Stay disciplined and keep it from slipping.'**
  String get insightStrengthStartSmallType1GoToBedEarly;

  /// No description provided for @insightStrengthStartSmallType1Gym.
  ///
  /// In en, this message translates to:
  /// **'Your gym routine habit is slipping. Do not let this routine fall off now.|You have been off track with your gym routine. Get to the gym today and protect the habit.|Momentum on your gym routine is fading. Keep it alive by training today.|Do not let your gym routine become inconsistent. Lock in and train today.|You wanted to build your gym routine for a reason. Stay disciplined and keep it from slipping.'**
  String get insightStrengthStartSmallType1Gym;

  /// No description provided for @insightStrengthStartSmallType1Medications.
  ///
  /// In en, this message translates to:
  /// **'Your medication habit is slipping. Do not let this routine fall off now.|You have been off track with taking your medications. Take them today and protect the habit.|Momentum on taking your medications is fading. Keep it alive by taking them on time today.|Do not let your medication schedule become inconsistent. Lock in and take them today.|You started taking your medications on time for a reason. Stay disciplined and keep it from slipping.'**
  String get insightStrengthStartSmallType1Medications;

  /// No description provided for @insightStrengthStartSmallType1Nutrition.
  ///
  /// In en, this message translates to:
  /// **'Your nutrition plan habit is slipping. Do not let this routine fall off now.|You have been off track with your nutrition plan. Follow your plan today and protect the habit.|Momentum on your nutrition plan is fading. Keep it alive by sticking to your plan today.|Do not let your nutrition plan become inconsistent. Lock in and follow it today.|You wanted to start your nutrition plan for a reason. Stay disciplined and keep it from slipping.'**
  String get insightStrengthStartSmallType1Nutrition;

  /// No description provided for @insightStrengthStartSmallType1Praying.
  ///
  /// In en, this message translates to:
  /// **'Your praying habit is slipping. Do not let this routine fall off now.|You have been off track with praying consistently. Pray today and protect the habit.|Momentum on praying consistently is fading. Keep it alive by praying today.|Do not let praying consistently become inconsistent. Lock in and pray today.|You wanted to start praying consistently for a reason. Stay disciplined and keep it from slipping.'**
  String get insightStrengthStartSmallType1Praying;

  /// No description provided for @insightStrengthStartSmallType1ProductivitySession.
  ///
  /// In en, this message translates to:
  /// **'Your productivity sessions habit is slipping. Do not let this routine fall off now.|You have been off track with your productivity sessions. Do a focused session today and protect the habit.|Momentum on your productivity sessions is fading. Keep it alive by doing a session today.|Do not let your productivity sessions become inconsistent. Lock in and do a focused block today.|You wanted to start your productivity sessions for a reason. Stay disciplined and keep it from slipping.'**
  String get insightStrengthStartSmallType1ProductivitySession;

  /// No description provided for @insightStrengthStartSmallType1Read.
  ///
  /// In en, this message translates to:
  /// **'Your reading habit is slipping. Do not let this routine fall off now.|You have been off track with your reading habit. Read a few pages today and protect the habit.|Momentum on your reading habit is fading. Keep it alive by reading something today.|Do not let your reading habit become inconsistent. Lock in and read today.|You wanted to start your reading habit for a reason. Stay disciplined and keep it from slipping.'**
  String get insightStrengthStartSmallType1Read;

  /// No description provided for @insightStrengthStartSmallType1Research.
  ///
  /// In en, this message translates to:
  /// **'Your research habit is slipping. Do not let this routine fall off now.|You have been off track with your research habit. Do some research today and protect the habit.|Momentum on your research habit is fading. Keep it alive by researching today.|Do not let your research habit become inconsistent. Lock in and do your research today.|You wanted to start your research habit for a reason. Stay disciplined and keep it from slipping.'**
  String get insightStrengthStartSmallType1Research;

  /// No description provided for @insightStrengthStartSmallType1Running.
  ///
  /// In en, this message translates to:
  /// **'Your running routine habit is slipping. Do not let this routine fall off now.|You have been off track with your running routine. Get out for a run today and protect the habit.|Momentum on your running routine is fading. Keep it alive by going for a run today.|Do not let your running routine become inconsistent. Lock in and run today.|You wanted to build your running routine for a reason. Stay disciplined and keep it from slipping.'**
  String get insightStrengthStartSmallType1Running;

  /// No description provided for @insightStrengthStartSmallType1Shower.
  ///
  /// In en, this message translates to:
  /// **'Your shower habit is slipping. Do not let this routine fall off now.|You have been off track with taking your shower. Take your shower today and protect the habit.|Momentum on taking your shower is fading. Keep it alive by showering today.|Do not let your shower routine become inconsistent. Lock in and take your shower today.|You wanted to start taking your shower regularly for a reason. Stay disciplined and keep it from slipping.'**
  String get insightStrengthStartSmallType1Shower;

  /// No description provided for @insightStrengthStartSmallType1SkinCare.
  ///
  /// In en, this message translates to:
  /// **'Your skin care routine habit is slipping. Do not let this routine fall off now.|You have been off track with your skin care routine. Do your skin care today and protect the habit.|Momentum on your skin care routine is fading. Keep it alive by doing your skin care today.|Do not let your skin care routine become inconsistent. Lock in and do it today.|You wanted to start your skin care routine for a reason. Stay disciplined and keep it from slipping.'**
  String get insightStrengthStartSmallType1SkinCare;

  /// No description provided for @insightStrengthStartSmallType1Studying.
  ///
  /// In en, this message translates to:
  /// **'Your studying habit is slipping. Do not let this routine fall off now.|You have been off track with your studying habit. Study today and protect the habit.|Momentum on your studying habit is fading. Keep it alive by studying today.|Do not let your studying habit become inconsistent. Lock in and study today.|You wanted to start your studying habit for a reason. Stay disciplined and keep it from slipping.'**
  String get insightStrengthStartSmallType1Studying;

  /// No description provided for @insightStrengthStartSmallType1WakeUpEarly.
  ///
  /// In en, this message translates to:
  /// **'Your wake up early habit is slipping. Do not let this routine fall off now.|You have been off track with waking up early. Set your alarm and wake up on time tomorrow.|Momentum on waking up early is fading. Keep it alive by getting up on time tomorrow.|Do not let waking up early become inconsistent. Lock in and set your alarm tonight.|You wanted to start waking up early for a reason. Stay disciplined and keep it from slipping.'**
  String get insightStrengthStartSmallType1WakeUpEarly;

  /// No description provided for @insightStrengthStartSmallType1Walk.
  ///
  /// In en, this message translates to:
  /// **'Your walking routine habit is slipping. Do not let this routine fall off now.|You have been off track with your walking routine. Go for a walk today and protect the habit.|Momentum on your walking routine is fading. Keep it alive by going for a walk today.|Do not let your walking routine become inconsistent. Lock in and walk today.|You wanted to build your walking routine for a reason. Stay disciplined and keep it from slipping.'**
  String get insightStrengthStartSmallType1Walk;

  /// No description provided for @insightStrengthStartSmallType1Work.
  ///
  /// In en, this message translates to:
  /// **'Your work habit is slipping. Do not let this routine fall off now.|You have been off track with your work habit. Do meaningful work today and protect the habit.|Momentum on your work habit is fading. Keep it alive by putting in work today.|Do not let your work habit become inconsistent. Lock in and do your work today.|You wanted to build your work habit for a reason. Stay disciplined and keep it from slipping.'**
  String get insightStrengthStartSmallType1Work;

  /// No description provided for @insightStrengthStartSmallType2BrushTeeth.
  ///
  /// In en, this message translates to:
  /// **'You have not been consistent with brushing your teeth lately. Strength dropped by {drop}% in the last few days. Recommended target: {fromValue} -> {toValue} to keep the habit alive.|Brushing your teeth has been weaker recently. Strength dropped by {drop}%. Move your target from {fromValue} to {toValue} to rebuild consistency.|Your teeth brushing consistency is down lately. Strength dropped by {drop}% in the last few days. Recommended target: {fromValue} -> {toValue} to recover momentum.|To protect your brushing habit, lower the target for now. Strength dropped by {drop}%. Recommended: {fromValue} -> {toValue}.|Brushing your teeth needs a reset. Strength dropped by {drop}%. Try {fromValue} -> {toValue} so this habit stays alive.'**
  String insightStrengthStartSmallType2BrushTeeth(
    Object drop,
    Object fromValue,
    Object toValue,
  );

  /// No description provided for @insightStrengthStartSmallType2DrinkWater.
  ///
  /// In en, this message translates to:
  /// **'You have not been consistent with drinking enough water lately. Strength dropped by {drop}% in the last few days. Recommended target: {fromValue} -> {toValue} to keep the habit alive.|Drinking enough water has been weaker recently. Strength dropped by {drop}%. Move your target from {fromValue} to {toValue} to rebuild consistency.|Your hydration consistency is down lately. Strength dropped by {drop}% in the last few days. Recommended target: {fromValue} -> {toValue} to recover momentum.|To protect your hydration habit, lower the target for now. Strength dropped by {drop}%. Recommended: {fromValue} -> {toValue}.|Drinking enough water needs a reset. Strength dropped by {drop}%. Try {fromValue} -> {toValue} so this habit stays alive.'**
  String insightStrengthStartSmallType2DrinkWater(
    Object drop,
    Object fromValue,
    Object toValue,
  );

  /// No description provided for @insightStrengthStartSmallType2Generic.
  ///
  /// In en, this message translates to:
  /// **'Consistency dropped on this habit. Strength dropped by {drop}% in the last few days. Recommended target: {fromValue} -> {toValue} to stabilize again.|You have been off track lately. Strength dropped by {drop}%. Try this target shift: {fromValue} -> {toValue} to rebuild rhythm.|Recent performance is slipping. Strength dropped by {drop}% in the last few days. Recommended target: {fromValue} -> {toValue} to get back on track.|This habit needs a lighter target for now. Strength dropped by {drop}%. Move from {fromValue} to {toValue} to improve consistency.|Your habit signal weakened recently. Strength dropped by {drop}%. Recommended target: {fromValue} -> {toValue} so you can stay consistent.'**
  String insightStrengthStartSmallType2Generic(
    Object drop,
    Object fromValue,
    Object toValue,
  );

  /// No description provided for @insightStrengthStartSmallType2GoToBedEarly.
  ///
  /// In en, this message translates to:
  /// **'You have not been consistent with going to bed early lately. Strength dropped by {drop}% in the last few days. Recommended target: {fromValue} -> {toValue} to keep the habit alive.|Going to bed early has been harder recently. Strength dropped by {drop}%. Move your target from {fromValue} to {toValue} to rebuild consistency.|Your bedtime consistency is down lately. Strength dropped by {drop}% in the last few days. Recommended target: {fromValue} -> {toValue} to recover momentum.|To protect your bedtime habit, lower the target for now. Strength dropped by {drop}%. Recommended: {fromValue} -> {toValue}.|Going to bed early needs a reset. Strength dropped by {drop}%. Try {fromValue} -> {toValue} so this habit stays alive.'**
  String insightStrengthStartSmallType2GoToBedEarly(
    Object drop,
    Object fromValue,
    Object toValue,
  );

  /// No description provided for @insightStrengthStartSmallType2Gym.
  ///
  /// In en, this message translates to:
  /// **'You have not been consistent with your gym routine lately. Strength dropped by {drop}% in the last few days. Recommended target: {fromValue} -> {toValue} to keep the habit alive.|Your gym routine has been weaker recently. Strength dropped by {drop}%. Move your target from {fromValue} to {toValue} to rebuild consistency.|Your gym consistency is down lately. Strength dropped by {drop}% in the last few days. Recommended target: {fromValue} -> {toValue} to recover momentum.|To protect your gym routine, lower the target for now. Strength dropped by {drop}%. Recommended: {fromValue} -> {toValue}.|Your gym routine needs a reset. Strength dropped by {drop}%. Try {fromValue} -> {toValue} so this habit stays alive.'**
  String insightStrengthStartSmallType2Gym(
    Object drop,
    Object fromValue,
    Object toValue,
  );

  /// No description provided for @insightStrengthStartSmallType2Medications.
  ///
  /// In en, this message translates to:
  /// **'You have not been consistent with taking your medications on time lately. Strength dropped by {drop}% in the last few days. Recommended target: {fromValue} -> {toValue} to keep the habit alive.|Taking your medications on time has been harder recently. Strength dropped by {drop}%. Move your target from {fromValue} to {toValue} to rebuild consistency.|Your medication consistency is down lately. Strength dropped by {drop}% in the last few days. Recommended target: {fromValue} -> {toValue} to recover momentum.|To protect your medication habit, lower the target for now. Strength dropped by {drop}%. Recommended: {fromValue} -> {toValue}.|Your medication habit needs a reset. Strength dropped by {drop}%. Try {fromValue} -> {toValue} so this habit stays alive.'**
  String insightStrengthStartSmallType2Medications(
    Object drop,
    Object fromValue,
    Object toValue,
  );

  /// No description provided for @insightStrengthStartSmallType2Nutrition.
  ///
  /// In en, this message translates to:
  /// **'You have not been consistent with your nutrition plan lately. Strength dropped by {drop}% in the last few days. Recommended target: {fromValue} -> {toValue} to keep the habit alive.|Your nutrition plan has been weaker recently. Strength dropped by {drop}%. Move your target from {fromValue} to {toValue} to rebuild consistency.|Your nutrition consistency is down lately. Strength dropped by {drop}% in the last few days. Recommended target: {fromValue} -> {toValue} to recover momentum.|To protect your nutrition plan, lower the target for now. Strength dropped by {drop}%. Recommended: {fromValue} -> {toValue}.|Your nutrition plan needs a reset. Strength dropped by {drop}%. Try {fromValue} -> {toValue} so this habit stays alive.'**
  String insightStrengthStartSmallType2Nutrition(
    Object drop,
    Object fromValue,
    Object toValue,
  );

  /// No description provided for @insightStrengthStartSmallType2Praying.
  ///
  /// In en, this message translates to:
  /// **'You have not been consistent with praying consistently lately. Strength dropped by {drop}% in the last few days. Recommended target: {fromValue} -> {toValue} to keep the habit alive.|Praying consistently has been harder recently. Strength dropped by {drop}%. Move your target from {fromValue} to {toValue} to rebuild consistency.|Your prayer consistency is down lately. Strength dropped by {drop}% in the last few days. Recommended target: {fromValue} -> {toValue} to recover momentum.|To protect your praying habit, lower the target for now. Strength dropped by {drop}%. Recommended: {fromValue} -> {toValue}.|Your praying habit needs a reset. Strength dropped by {drop}%. Try {fromValue} -> {toValue} so this habit stays alive.'**
  String insightStrengthStartSmallType2Praying(
    Object drop,
    Object fromValue,
    Object toValue,
  );

  /// No description provided for @insightStrengthStartSmallType2ProductivitySession.
  ///
  /// In en, this message translates to:
  /// **'You have not been consistent with your productivity sessions lately. Strength dropped by {drop}% in the last few days. Recommended target: {fromValue} -> {toValue} to keep the habit alive.|Your productivity sessions have been weaker recently. Strength dropped by {drop}%. Move your target from {fromValue} to {toValue} to rebuild consistency.|Your productivity consistency is down lately. Strength dropped by {drop}% in the last few days. Recommended target: {fromValue} -> {toValue} to recover momentum.|To protect your productivity sessions, lower the target for now. Strength dropped by {drop}%. Recommended: {fromValue} -> {toValue}.|Your productivity sessions need a reset. Strength dropped by {drop}%. Try {fromValue} -> {toValue} so this habit stays alive.'**
  String insightStrengthStartSmallType2ProductivitySession(
    Object drop,
    Object fromValue,
    Object toValue,
  );

  /// No description provided for @insightStrengthStartSmallType2Read.
  ///
  /// In en, this message translates to:
  /// **'You have not been consistent with your reading habit lately. Strength dropped by {drop}% in the last few days. Recommended target: {fromValue} -> {toValue} to keep the habit alive.|Your reading habit has been weaker recently. Strength dropped by {drop}%. Move your target from {fromValue} to {toValue} to rebuild consistency.|Your reading consistency is down lately. Strength dropped by {drop}% in the last few days. Recommended target: {fromValue} -> {toValue} to recover momentum.|To protect your reading habit, lower the target for now. Strength dropped by {drop}%. Recommended: {fromValue} -> {toValue}.|Your reading habit needs a reset. Strength dropped by {drop}%. Try {fromValue} -> {toValue} so this habit stays alive.'**
  String insightStrengthStartSmallType2Read(
    Object drop,
    Object fromValue,
    Object toValue,
  );

  /// No description provided for @insightStrengthStartSmallType2Research.
  ///
  /// In en, this message translates to:
  /// **'You have not been consistent with your research habit lately. Strength dropped by {drop}% in the last few days. Recommended target: {fromValue} -> {toValue} to keep the habit alive.|Your research habit has been weaker recently. Strength dropped by {drop}%. Move your target from {fromValue} to {toValue} to rebuild consistency.|Your research consistency is down lately. Strength dropped by {drop}% in the last few days. Recommended target: {fromValue} -> {toValue} to recover momentum.|To protect your research habit, lower the target for now. Strength dropped by {drop}%. Recommended: {fromValue} -> {toValue}.|Your research habit needs a reset. Strength dropped by {drop}%. Try {fromValue} -> {toValue} so this habit stays alive.'**
  String insightStrengthStartSmallType2Research(
    Object drop,
    Object fromValue,
    Object toValue,
  );

  /// No description provided for @insightStrengthStartSmallType2Running.
  ///
  /// In en, this message translates to:
  /// **'You have not been consistent with your running routine lately. Strength dropped by {drop}% in the last few days. Recommended target: {fromValue} -> {toValue} to keep the habit alive.|Your running routine has been weaker recently. Strength dropped by {drop}%. Move your target from {fromValue} to {toValue} to rebuild consistency.|Your running consistency is down lately. Strength dropped by {drop}% in the last few days. Recommended target: {fromValue} -> {toValue} to recover momentum.|To protect your running routine, lower the target for now. Strength dropped by {drop}%. Recommended: {fromValue} -> {toValue}.|Your running routine needs a reset. Strength dropped by {drop}%. Try {fromValue} -> {toValue} so this habit stays alive.'**
  String insightStrengthStartSmallType2Running(
    Object drop,
    Object fromValue,
    Object toValue,
  );

  /// No description provided for @insightStrengthStartSmallType2Shower.
  ///
  /// In en, this message translates to:
  /// **'You have not been consistent with taking your shower lately. Strength dropped by {drop}% in the last few days. Recommended target: {fromValue} -> {toValue} to keep the habit alive.|Taking your shower has been harder recently. Strength dropped by {drop}%. Move your target from {fromValue} to {toValue} to rebuild consistency.|Your shower consistency is down lately. Strength dropped by {drop}% in the last few days. Recommended target: {fromValue} -> {toValue} to recover momentum.|To protect your shower habit, lower the target for now. Strength dropped by {drop}%. Recommended: {fromValue} -> {toValue}.|Your shower habit needs a reset. Strength dropped by {drop}%. Try {fromValue} -> {toValue} so this habit stays alive.'**
  String insightStrengthStartSmallType2Shower(
    Object drop,
    Object fromValue,
    Object toValue,
  );

  /// No description provided for @insightStrengthStartSmallType2SkinCare.
  ///
  /// In en, this message translates to:
  /// **'You have not been consistent with your skin care routine lately. Strength dropped by {drop}% in the last few days. Recommended target: {fromValue} -> {toValue} to keep the habit alive.|Your skin care routine has been weaker recently. Strength dropped by {drop}%. Move your target from {fromValue} to {toValue} to rebuild consistency.|Your skin care consistency is down lately. Strength dropped by {drop}% in the last few days. Recommended target: {fromValue} -> {toValue} to recover momentum.|To protect your skin care routine, lower the target for now. Strength dropped by {drop}%. Recommended: {fromValue} -> {toValue}.|Your skin care routine needs a reset. Strength dropped by {drop}%. Try {fromValue} -> {toValue} so this habit stays alive.'**
  String insightStrengthStartSmallType2SkinCare(
    Object drop,
    Object fromValue,
    Object toValue,
  );

  /// No description provided for @insightStrengthStartSmallType2Studying.
  ///
  /// In en, this message translates to:
  /// **'You have not been consistent with your studying habit lately. Strength dropped by {drop}% in the last few days. Recommended target: {fromValue} -> {toValue} to keep the habit alive.|Your studying habit has been weaker recently. Strength dropped by {drop}%. Move your target from {fromValue} to {toValue} to rebuild consistency.|Your studying consistency is down lately. Strength dropped by {drop}% in the last few days. Recommended target: {fromValue} -> {toValue} to recover momentum.|To protect your studying habit, lower the target for now. Strength dropped by {drop}%. Recommended: {fromValue} -> {toValue}.|Your studying habit needs a reset. Strength dropped by {drop}%. Try {fromValue} -> {toValue} so this habit stays alive.'**
  String insightStrengthStartSmallType2Studying(
    Object drop,
    Object fromValue,
    Object toValue,
  );

  /// No description provided for @insightStrengthStartSmallType2WakeUpEarly.
  ///
  /// In en, this message translates to:
  /// **'You have not been consistent with waking up early lately. Strength dropped by {drop}% in the last few days. Recommended target: {fromValue} -> {toValue} to keep the habit alive.|Waking up early has been harder recently. Strength dropped by {drop}%. Move your target from {fromValue} to {toValue} to rebuild consistency.|Your morning routine consistency is down lately. Strength dropped by {drop}% in the last few days. Recommended target: {fromValue} -> {toValue} to recover momentum.|To protect your wake up early habit, lower the target for now. Strength dropped by {drop}%. Recommended: {fromValue} -> {toValue}.|Waking up early needs a reset. Strength dropped by {drop}%. Try {fromValue} -> {toValue} so this habit stays alive.'**
  String insightStrengthStartSmallType2WakeUpEarly(
    Object drop,
    Object fromValue,
    Object toValue,
  );

  /// No description provided for @insightStrengthStartSmallType2Walk.
  ///
  /// In en, this message translates to:
  /// **'You have not been consistent with your walking routine lately. Strength dropped by {drop}% in the last few days. Recommended target: {fromValue} -> {toValue} to keep the habit alive.|Your walking routine has been weaker recently. Strength dropped by {drop}%. Move your target from {fromValue} to {toValue} to rebuild consistency.|Your walking consistency is down lately. Strength dropped by {drop}% in the last few days. Recommended target: {fromValue} -> {toValue} to recover momentum.|To protect your walking routine, lower the target for now. Strength dropped by {drop}%. Recommended: {fromValue} -> {toValue}.|Your walking routine needs a reset. Strength dropped by {drop}%. Try {fromValue} -> {toValue} so this habit stays alive.'**
  String insightStrengthStartSmallType2Walk(
    Object drop,
    Object fromValue,
    Object toValue,
  );

  /// No description provided for @insightStrengthStartSmallType2Work.
  ///
  /// In en, this message translates to:
  /// **'You have not been consistent with your work habit lately. Strength dropped by {drop}% in the last few days. Recommended target: {fromValue} -> {toValue} to keep the habit alive.|Your work habit has been weaker recently. Strength dropped by {drop}%. Move your target from {fromValue} to {toValue} to rebuild consistency.|Your work consistency is down lately. Strength dropped by {drop}% in the last few days. Recommended target: {fromValue} -> {toValue} to recover momentum.|To protect your work habit, lower the target for now. Strength dropped by {drop}%. Recommended: {fromValue} -> {toValue}.|Your work habit needs a reset. Strength dropped by {drop}%. Try {fromValue} -> {toValue} so this habit stays alive.'**
  String insightStrengthStartSmallType2Work(
    Object drop,
    Object fromValue,
    Object toValue,
  );

  /// No description provided for @invalidTime.
  ///
  /// In en, this message translates to:
  /// **'Invalid Time'**
  String get invalidTime;

  /// No description provided for @keepYourDataSafeByBackingItUpToGoogleDrive.
  ///
  /// In en, this message translates to:
  /// **'Keep your data safe by backing it up to Google Drive.'**
  String get keepYourDataSafeByBackingItUpToGoogleDrive;

  /// No description provided for @label.
  ///
  /// In en, this message translates to:
  /// **'Label'**
  String get label;

  /// No description provided for @leaveSetup.
  ///
  /// In en, this message translates to:
  /// **'Leave setup?'**
  String get leaveSetup;

  /// No description provided for @logDuration.
  ///
  /// In en, this message translates to:
  /// **'Log duration'**
  String get logDuration;

  /// No description provided for @logProgress.
  ///
  /// In en, this message translates to:
  /// **'Log progress'**
  String get logProgress;

  /// No description provided for @makesWidgetsLookMoreGlassy.
  ///
  /// In en, this message translates to:
  /// **'Makes widgets look more glassy'**
  String get makesWidgetsLookMoreGlassy;

  /// No description provided for @manageYourNotificationPreferences.
  ///
  /// In en, this message translates to:
  /// **'Manage your notification preferences'**
  String get manageYourNotificationPreferences;

  /// No description provided for @manageYourSubscriptionsAndBillingPlansHere.
  ///
  /// In en, this message translates to:
  /// **'Manage your subscriptions and billing plans here.'**
  String get manageYourSubscriptionsAndBillingPlansHere;

  /// No description provided for @manageYourSubscriptionsAndViewPremiumBenefits.
  ///
  /// In en, this message translates to:
  /// **'Manage your subscriptions and view premium benefits'**
  String get manageYourSubscriptionsAndViewPremiumBenefits;

  /// No description provided for @midday.
  ///
  /// In en, this message translates to:
  /// **'Mid-day'**
  String get midday;

  /// No description provided for @middayCheckinTimeForYourHabits.
  ///
  /// In en, this message translates to:
  /// **'Mid-day check-in time for your habits'**
  String get middayCheckinTimeForYourHabits;

  /// No description provided for @minutes.
  ///
  /// In en, this message translates to:
  /// **'Minutes'**
  String get minutes;

  /// No description provided for @missingPermissions.
  ///
  /// In en, this message translates to:
  /// **'Missing Permissions'**
  String get missingPermissions;

  /// No description provided for @mon.
  ///
  /// In en, this message translates to:
  /// **'Mon'**
  String get mon;

  /// No description provided for @moreOptions.
  ///
  /// In en, this message translates to:
  /// **'More options'**
  String get moreOptions;

  /// No description provided for @never.
  ///
  /// In en, this message translates to:
  /// **'Never'**
  String get never;

  /// No description provided for @newHabit.
  ///
  /// In en, this message translates to:
  /// **'New Habit'**
  String get newHabit;

  /// No description provided for @noHabitsFoundUsingDefaultCategoryOrder.
  ///
  /// In en, this message translates to:
  /// **'No habits found, using default category order.'**
  String get noHabitsFoundUsingDefaultCategoryOrder;

  /// No description provided for @noHabitsYet.
  ///
  /// In en, this message translates to:
  /// **'No habits yet.'**
  String get noHabitsYet;

  /// No description provided for @noOfferingsAvailable.
  ///
  /// In en, this message translates to:
  /// **'No offerings available'**
  String get noOfferingsAvailable;

  /// No description provided for @noTag.
  ///
  /// In en, this message translates to:
  /// **'No tag'**
  String get noTag;

  /// No description provided for @notCompleted.
  ///
  /// In en, this message translates to:
  /// **'Not completed'**
  String get notCompleted;

  /// No description provided for @notNow.
  ///
  /// In en, this message translates to:
  /// **'Not now'**
  String get notNow;

  /// No description provided for @notes.
  ///
  /// In en, this message translates to:
  /// **'Notes'**
  String get notes;

  /// No description provided for @notificationAmountLabelFocus.
  ///
  /// In en, this message translates to:
  /// **'Today\'s target is {target} {label}.|Your number for today: {target} {label}. Start with one.|Today\'s dose: {target} {label}. Clear target, simple execution.|Today asks for {target} {label}. You know the rhythm.|Target for today: {target} {label}. A precise goal is a powerful cue.'**
  String notificationAmountLabelFocus(Object label, Object target);

  /// No description provided for @notificationCombinedAmountAlmostDone.
  ///
  /// In en, this message translates to:
  /// **'Only {remaining} left, {encouragement}.'**
  String notificationCombinedAmountAlmostDone(
    Object encouragement,
    Object remaining,
  );

  /// No description provided for @notificationCombinedAmountCompleted.
  ///
  /// In en, this message translates to:
  /// **'Target already reached, well done.|You\'ve completed today\'s target, congratulations!|You\'ve already hit your goal today — great job!|The target has already been met, awesome!|You\'ve already reached today\'s target, excellent work!'**
  String get notificationCombinedAmountCompleted;

  /// No description provided for @notificationCombinedAmountInProgress.
  ///
  /// In en, this message translates to:
  /// **'You are at {progress}, {encouragement}.'**
  String notificationCombinedAmountInProgress(
    Object encouragement,
    Object progress,
  );

  /// No description provided for @notificationCombinedAmountNotStarted.
  ///
  /// In en, this message translates to:
  /// **'Start now, even one step counts, {encouragement}.'**
  String notificationCombinedAmountNotStarted(Object encouragement);

  /// No description provided for @notificationCombinedDurationAlmostDone.
  ///
  /// In en, this message translates to:
  /// **'Only {remaining} left, {encouragement}.'**
  String notificationCombinedDurationAlmostDone(
    Object encouragement,
    Object remaining,
  );

  /// No description provided for @notificationCombinedDurationCompleted.
  ///
  /// In en, this message translates to:
  /// **'Target reached already, {encouragement}.'**
  String notificationCombinedDurationCompleted(Object encouragement);

  /// No description provided for @notificationCombinedDurationInProgress.
  ///
  /// In en, this message translates to:
  /// **'You are at {progress}, {encouragement}.'**
  String notificationCombinedDurationInProgress(
    Object encouragement,
    Object progress,
  );

  /// No description provided for @notificationCombinedDurationNotStarted.
  ///
  /// In en, this message translates to:
  /// **'Start a short session now, {encouragement}.'**
  String notificationCombinedDurationNotStarted(Object encouragement);

  /// No description provided for @notificationCombinedFresh.
  ///
  /// In en, this message translates to:
  /// **'You started this habit {days} days ago, {encouragement}.'**
  String notificationCombinedFresh(Object days, Object encouragement);

  /// No description provided for @notificationCombinedGeneral.
  ///
  /// In en, this message translates to:
  /// **'{encouragement}.'**
  String notificationCombinedGeneral(Object encouragement);

  /// No description provided for @notificationCombinedOneOff.
  ///
  /// In en, this message translates to:
  /// **'Don\'t miss today, it\'s your last {period} chance and {encouragement}.'**
  String notificationCombinedOneOff(Object encouragement, Object period);

  /// No description provided for @notificationEncourageBrushTeeth1.
  ///
  /// In en, this message translates to:
  /// **'keeping your hygiene streak strong'**
  String get notificationEncourageBrushTeeth1;

  /// No description provided for @notificationEncourageBrushTeeth2.
  ///
  /// In en, this message translates to:
  /// **'protecting your routine with a quick win'**
  String get notificationEncourageBrushTeeth2;

  /// No description provided for @notificationEncourageBrushTeeth3.
  ///
  /// In en, this message translates to:
  /// **'staying consistent with basic care'**
  String get notificationEncourageBrushTeeth3;

  /// No description provided for @notificationEncourageDrinkWater1.
  ///
  /// In en, this message translates to:
  /// **'hydration now supports your whole system'**
  String get notificationEncourageDrinkWater1;

  /// No description provided for @notificationEncourageDrinkWater2.
  ///
  /// In en, this message translates to:
  /// **'one glass now keeps your energy steadier'**
  String get notificationEncourageDrinkWater2;

  /// No description provided for @notificationEncourageDrinkWater3.
  ///
  /// In en, this message translates to:
  /// **'small hydration reps improve daily performance'**
  String get notificationEncourageDrinkWater3;

  /// No description provided for @notificationEncourageGeneric1.
  ///
  /// In en, this message translates to:
  /// **'showing up today keeps the habit alive'**
  String get notificationEncourageGeneric1;

  /// No description provided for @notificationEncourageGeneric2.
  ///
  /// In en, this message translates to:
  /// **'a small action now protects your momentum'**
  String get notificationEncourageGeneric2;

  /// No description provided for @notificationEncourageGeneric3.
  ///
  /// In en, this message translates to:
  /// **'consistency today makes tomorrow easier'**
  String get notificationEncourageGeneric3;

  /// No description provided for @notificationEncourageGoToBedEarly1.
  ///
  /// In en, this message translates to:
  /// **'protecting tonight helps tomorrow feel lighter'**
  String get notificationEncourageGoToBedEarly1;

  /// No description provided for @notificationEncourageGoToBedEarly10.
  ///
  /// In en, this message translates to:
  /// **'this evening decision helps your whole week run smoother'**
  String get notificationEncourageGoToBedEarly10;

  /// No description provided for @notificationEncourageGoToBedEarly2.
  ///
  /// In en, this message translates to:
  /// **'an earlier bedtime now gives your mind a cleaner start'**
  String get notificationEncourageGoToBedEarly2;

  /// No description provided for @notificationEncourageGoToBedEarly3.
  ///
  /// In en, this message translates to:
  /// **'this choice tonight sets up a better morning'**
  String get notificationEncourageGoToBedEarly3;

  /// No description provided for @notificationEncourageGoToBedEarly4.
  ///
  /// In en, this message translates to:
  /// **'sleep consistency now pays off all day tomorrow'**
  String get notificationEncourageGoToBedEarly4;

  /// No description provided for @notificationEncourageGoToBedEarly5.
  ///
  /// In en, this message translates to:
  /// **'one calm night routine protects your energy curve'**
  String get notificationEncourageGoToBedEarly5;

  /// No description provided for @notificationEncourageGoToBedEarly6.
  ///
  /// In en, this message translates to:
  /// **'ending the day on time keeps your rhythm stable'**
  String get notificationEncourageGoToBedEarly6;

  /// No description provided for @notificationEncourageGoToBedEarly7.
  ///
  /// In en, this message translates to:
  /// **'better sleep timing is a quiet performance advantage'**
  String get notificationEncourageGoToBedEarly7;

  /// No description provided for @notificationEncourageGoToBedEarly8.
  ///
  /// In en, this message translates to:
  /// **'an earlier lights-out keeps your recovery on track'**
  String get notificationEncourageGoToBedEarly8;

  /// No description provided for @notificationEncourageGoToBedEarly9.
  ///
  /// In en, this message translates to:
  /// **'small bedtime discipline creates stronger mornings'**
  String get notificationEncourageGoToBedEarly9;

  /// No description provided for @notificationEncourageGym1.
  ///
  /// In en, this message translates to:
  /// **'one gym rep today keeps your standard high'**
  String get notificationEncourageGym1;

  /// No description provided for @notificationEncourageGym2.
  ///
  /// In en, this message translates to:
  /// **'showing up now protects your strength momentum'**
  String get notificationEncourageGym2;

  /// No description provided for @notificationEncourageGym3.
  ///
  /// In en, this message translates to:
  /// **'today\'s session compounds over time'**
  String get notificationEncourageGym3;

  /// No description provided for @notificationEncourageMedications1.
  ///
  /// In en, this message translates to:
  /// **'timing this right protects your health routine'**
  String get notificationEncourageMedications1;

  /// No description provided for @notificationEncourageMedications2.
  ///
  /// In en, this message translates to:
  /// **'staying on schedule keeps your baseline stable'**
  String get notificationEncourageMedications2;

  /// No description provided for @notificationEncourageMedications3.
  ///
  /// In en, this message translates to:
  /// **'this step supports your long-term wellbeing'**
  String get notificationEncourageMedications3;

  /// No description provided for @notificationEncourageNutrition1.
  ///
  /// In en, this message translates to:
  /// **'one intentional choice now supports your baseline'**
  String get notificationEncourageNutrition1;

  /// No description provided for @notificationEncourageNutrition2.
  ///
  /// In en, this message translates to:
  /// **'small nutrition wins add up fast'**
  String get notificationEncourageNutrition2;

  /// No description provided for @notificationEncourageNutrition3.
  ///
  /// In en, this message translates to:
  /// **'consistency here improves everything else'**
  String get notificationEncourageNutrition3;

  /// No description provided for @notificationEncourageProductivitySession1.
  ///
  /// In en, this message translates to:
  /// **'one focused session protects deep work time'**
  String get notificationEncourageProductivitySession1;

  /// No description provided for @notificationEncourageProductivitySession2.
  ///
  /// In en, this message translates to:
  /// **'a clean focus block now can change your day'**
  String get notificationEncourageProductivitySession2;

  /// No description provided for @notificationEncourageProductivitySession3.
  ///
  /// In en, this message translates to:
  /// **'consistency in focus drives better output'**
  String get notificationEncourageProductivitySession3;

  /// No description provided for @notificationEncourageRead1.
  ///
  /// In en, this message translates to:
  /// **'a few pages now keep your reading identity strong'**
  String get notificationEncourageRead1;

  /// No description provided for @notificationEncourageRead2.
  ///
  /// In en, this message translates to:
  /// **'small daily reading compounds into real progress'**
  String get notificationEncourageRead2;

  /// No description provided for @notificationEncourageRead3.
  ///
  /// In en, this message translates to:
  /// **'showing up today keeps the streak alive'**
  String get notificationEncourageRead3;

  /// No description provided for @notificationEncourageResearch1.
  ///
  /// In en, this message translates to:
  /// **'one insight today moves your work forward'**
  String get notificationEncourageResearch1;

  /// No description provided for @notificationEncourageResearch2.
  ///
  /// In en, this message translates to:
  /// **'steady exploration compounds into clarity'**
  String get notificationEncourageResearch2;

  /// No description provided for @notificationEncourageResearch3.
  ///
  /// In en, this message translates to:
  /// **'capturing one finding now keeps momentum'**
  String get notificationEncourageResearch3;

  /// No description provided for @notificationEncourageRunning1.
  ///
  /// In en, this message translates to:
  /// **'one training rep today builds endurance'**
  String get notificationEncourageRunning1;

  /// No description provided for @notificationEncourageRunning2.
  ///
  /// In en, this message translates to:
  /// **'showing up now strengthens your running baseline'**
  String get notificationEncourageRunning2;

  /// No description provided for @notificationEncourageRunning3.
  ///
  /// In en, this message translates to:
  /// **'this effort keeps your fitness momentum real'**
  String get notificationEncourageRunning3;

  /// No description provided for @notificationEncourageShower1.
  ///
  /// In en, this message translates to:
  /// **'a quick reset can lift your focus'**
  String get notificationEncourageShower1;

  /// No description provided for @notificationEncourageShower2.
  ///
  /// In en, this message translates to:
  /// **'this routine helps you feel switched on'**
  String get notificationEncourageShower2;

  /// No description provided for @notificationEncourageShower3.
  ///
  /// In en, this message translates to:
  /// **'a clean reset keeps your day moving'**
  String get notificationEncourageShower3;

  /// No description provided for @notificationEncourageSkinCare1.
  ///
  /// In en, this message translates to:
  /// **'protecting your skin with one steady step'**
  String get notificationEncourageSkinCare1;

  /// No description provided for @notificationEncourageSkinCare2.
  ///
  /// In en, this message translates to:
  /// **'making consistency your skincare advantage'**
  String get notificationEncourageSkinCare2;

  /// No description provided for @notificationEncourageSkinCare3.
  ///
  /// In en, this message translates to:
  /// **'keeping your routine reliable and simple'**
  String get notificationEncourageSkinCare3;

  /// No description provided for @notificationEncourageStudying1.
  ///
  /// In en, this message translates to:
  /// **'one focused block now builds learning momentum'**
  String get notificationEncourageStudying1;

  /// No description provided for @notificationEncourageStudying2.
  ///
  /// In en, this message translates to:
  /// **'showing up today keeps knowledge compounding'**
  String get notificationEncourageStudying2;

  /// No description provided for @notificationEncourageStudying3.
  ///
  /// In en, this message translates to:
  /// **'small sessions consistently beat cramming'**
  String get notificationEncourageStudying3;

  /// No description provided for @notificationEncourageWakeUpEarly1.
  ///
  /// In en, this message translates to:
  /// **'starting your day with intention'**
  String get notificationEncourageWakeUpEarly1;

  /// No description provided for @notificationEncourageWakeUpEarly2.
  ///
  /// In en, this message translates to:
  /// **'keeping your morning rhythm consistent'**
  String get notificationEncourageWakeUpEarly2;

  /// No description provided for @notificationEncourageWakeUpEarly3.
  ///
  /// In en, this message translates to:
  /// **'giving yourself a calmer start'**
  String get notificationEncourageWakeUpEarly3;

  /// No description provided for @notificationEncourageWalk1.
  ///
  /// In en, this message translates to:
  /// **'a short walk is enough to keep momentum'**
  String get notificationEncourageWalk1;

  /// No description provided for @notificationEncourageWalk2.
  ///
  /// In en, this message translates to:
  /// **'moving now helps your energy and focus'**
  String get notificationEncourageWalk2;

  /// No description provided for @notificationEncourageWalk3.
  ///
  /// In en, this message translates to:
  /// **'this simple rep supports long-term consistency'**
  String get notificationEncourageWalk3;

  /// No description provided for @notificationEncourageWork1.
  ///
  /// In en, this message translates to:
  /// **'starting now creates real traction'**
  String get notificationEncourageWork1;

  /// No description provided for @notificationEncourageWork2.
  ///
  /// In en, this message translates to:
  /// **'one meaningful push can unlock your day'**
  String get notificationEncourageWork2;

  /// No description provided for @notificationEncourageWork3.
  ///
  /// In en, this message translates to:
  /// **'consistent execution keeps progress visible'**
  String get notificationEncourageWork3;

  /// No description provided for @notificationFallbackGeneric.
  ///
  /// In en, this message translates to:
  /// **'Small actions today create long-term momentum.'**
  String get notificationFallbackGeneric;

  /// No description provided for @notificationFallbackTitle.
  ///
  /// In en, this message translates to:
  /// **'Habit reminder'**
  String get notificationFallbackTitle;

  /// No description provided for @notificationFreshnessBrandNew.
  ///
  /// In en, this message translates to:
  /// **'Time for this brand new habit to shine!'**
  String get notificationFreshnessBrandNew;

  /// No description provided for @notificationFreshnessEstablishedDays.
  ///
  /// In en, this message translates to:
  /// **'You have been building this for {days} days so far. Keep compounding wins.'**
  String notificationFreshnessEstablishedDays(Object days);

  /// No description provided for @notificationFreshnessNewDays.
  ///
  /// In en, this message translates to:
  /// **'You started {days} ago. Keep it up!|Day {days}. The early days are the foundation — solid work.|You started {days} days ago. Each one matters equally.'**
  String notificationFreshnessNewDays(Object days);

  /// No description provided for @notificationOptional.
  ///
  /// In en, this message translates to:
  /// **'This one is optional today, but still mind giving it a try?|You got some extra time?'**
  String get notificationOptional;

  /// No description provided for @notificationPeriodMonthly.
  ///
  /// In en, this message translates to:
  /// **'monthly'**
  String get notificationPeriodMonthly;

  /// No description provided for @notificationPeriodWeekly.
  ///
  /// In en, this message translates to:
  /// **'weekly'**
  String get notificationPeriodWeekly;

  /// No description provided for @notificationPremadeBrushTeeth.
  ///
  /// In en, this message translates to:
  /// **'Quick hygiene win now keeps your routine sharp.'**
  String get notificationPremadeBrushTeeth;

  /// No description provided for @notificationPremadeDrinkWater.
  ///
  /// In en, this message translates to:
  /// **'Hydrate now and keep your body performing well.'**
  String get notificationPremadeDrinkWater;

  /// No description provided for @notificationPremadeGoToBedEarly.
  ///
  /// In en, this message translates to:
  /// **'Protect tonight so tomorrow starts easier.'**
  String get notificationPremadeGoToBedEarly;

  /// No description provided for @notificationPremadeGym.
  ///
  /// In en, this message translates to:
  /// **'Show up for a solid gym rep and build consistency.'**
  String get notificationPremadeGym;

  /// No description provided for @notificationPremadeMedications.
  ///
  /// In en, this message translates to:
  /// **'Take your meds on time to protect your health baseline.'**
  String get notificationPremadeMedications;

  /// No description provided for @notificationPremadeNutrition.
  ///
  /// In en, this message translates to:
  /// **'Make one intentional nutrition choice right now.'**
  String get notificationPremadeNutrition;

  /// No description provided for @notificationPremadePraying.
  ///
  /// In en, this message translates to:
  /// **'Take a calm moment now and reconnect with intention.'**
  String get notificationPremadePraying;

  /// No description provided for @notificationPremadeProductivitySession.
  ///
  /// In en, this message translates to:
  /// **'Run one focused session and protect deep work time.'**
  String get notificationPremadeProductivitySession;

  /// No description provided for @notificationPremadeRead.
  ///
  /// In en, this message translates to:
  /// **'Read a little now and let consistency do the rest.'**
  String get notificationPremadeRead;

  /// No description provided for @notificationPremadeResearch.
  ///
  /// In en, this message translates to:
  /// **'Capture one useful insight and move your research forward.'**
  String get notificationPremadeResearch;

  /// No description provided for @notificationPremadeRunning.
  ///
  /// In en, this message translates to:
  /// **'Lace up and collect a strong training rep today.'**
  String get notificationPremadeRunning;

  /// No description provided for @notificationPremadeShower.
  ///
  /// In en, this message translates to:
  /// **'Reset your energy with this simple routine.'**
  String get notificationPremadeShower;

  /// No description provided for @notificationPremadeSkinCare.
  ///
  /// In en, this message translates to:
  /// **'Take care of your skin now to stay consistent.'**
  String get notificationPremadeSkinCare;

  /// No description provided for @notificationPremadeStudying.
  ///
  /// In en, this message translates to:
  /// **'Start a focused study block and build learning momentum.'**
  String get notificationPremadeStudying;

  /// No description provided for @notificationPremadeWakeUpEarly.
  ///
  /// In en, this message translates to:
  /// **'A strong start to your day begins with this choice.'**
  String get notificationPremadeWakeUpEarly;

  /// No description provided for @notificationPremadeWalk.
  ///
  /// In en, this message translates to:
  /// **'A short walk now is enough to keep momentum alive.'**
  String get notificationPremadeWalk;

  /// No description provided for @notificationPremadeWork.
  ///
  /// In en, this message translates to:
  /// **'Start your most important task and gain traction.'**
  String get notificationPremadeWork;

  /// No description provided for @notificationProgressAlmostDoneAmount.
  ///
  /// In en, this message translates to:
  /// **'You are so close. Just {remaining} {label} left.|{remaining} {label} left. This is your rhythm — lean into it.|{remaining} {label} to go. You\'ve already done the majority.|Almost there — {remaining} {label} separates you from done.|You\'re {remaining} {label} away from your target. Finish strong.|The finish line is close. Just {remaining} {label} to wrap up.'**
  String notificationProgressAlmostDoneAmount(Object label, Object remaining);

  /// No description provided for @notificationProgressAlmostDoneDuration.
  ///
  /// In en, this message translates to:
  /// **'Only {remaining} left. Tune in for a little bit more and you\'re done!|{remaining} to go. You can always do just a little more.|{remaining} remaining. Finishing is its own reward.|{remaining} to go. You can do this!'**
  String notificationProgressAlmostDoneDuration(Object remaining);

  /// No description provided for @notificationProgressCompletedAmount.
  ///
  /// In en, this message translates to:
  /// **'You already hit {completed} {label}. Ready for more?|{completed} {label} done. Momentum is on your side now.|{completed} {label} in the bank. Your habit is working.|Nice — {completed} {label} completed. Want to stretch a little?'**
  String notificationProgressCompletedAmount(Object completed, Object label);

  /// No description provided for @notificationProgressCompletedDuration.
  ///
  /// In en, this message translates to:
  /// **'Target done: {completed} done already.|Time target hit: {completed}. You showed up and stayed.|{completed} of focused time. Done. That\'s real commitment.|Session complete: {completed}. Your consistency just grew.|{completed} logged. Your future self will thank you.|Target time reached: {completed}. Great use of focused effort.'**
  String notificationProgressCompletedDuration(Object completed);

  /// No description provided for @notificationProgressInProgressAmount.
  ///
  /// In en, this message translates to:
  /// **'{completed} out of {target} {label}. Get on it!.|You\'ve already logged {completed} {label}. Great start.|{completed}/{target} {label} so far. Keep the pace steady.|{completed} done, {remaining} to go. You\'ve got this.|{completed} out of {target}. Keep going.'**
  String notificationProgressInProgressAmount(
    Object completed,
    Object label,
    Object remaining,
    Object target,
  );

  /// No description provided for @notificationProgressInProgressDuration.
  ///
  /// In en, this message translates to:
  /// **'{completed} so far, your goal is {target} so keep it up!|You\'ve done the hard part — starting. Keep rolling.|You\'ve logged {completed} of {target}. Stay in the zone.|{completed} of {target} completed. That\'s good, keep it up!'**
  String notificationProgressInProgressDuration(
    Object completed,
    Object target,
  );

  /// No description provided for @notificationProgressNoTracking.
  ///
  /// In en, this message translates to:
  /// **'Small action now keeps this habit alive.|Don\'t let this habit fade, a little effort now protects your momentum.|Consistency today makes tomorrow easier. Mind giving it a try?|Don\'t forget about your habit today!|A small action now keeps your habit strong.|Hey there! Time for your habiiit!|One small step keeps the streak alive.|Done is better than perfect. Get it done.|Consistency compounds. One more day matters.|Your habit is a promise to yourself. Keep it.|Same habit, one day stronger. Keep building.|You don\'t need motivation. Just start.|Think of this as a gift to your future self. Get on it!|You\'re building something important. Keep going.|Making time for what matters. That\'s you.|Curious what happens when you never skip?|Habit used notification; What\'s your move?|Time to act on your plan.|Don\'t break the chain. One more day.|No need to be perfect. Just need to be present.|Small actions today = big results tomorrow.'**
  String get notificationProgressNoTracking;

  /// No description provided for @notificationProgressNotStartedAmount.
  ///
  /// In en, this message translates to:
  /// **'Begin with 1 {label} only and build momentum. It\'s easy!|You don\'t need motivation. Just start.|The hardest part is starting. You can do it!'**
  String notificationProgressNotStartedAmount(Object label);

  /// No description provided for @notificationProgressNotStartedDuration.
  ///
  /// In en, this message translates to:
  /// **'Start with a short session at least!|You don\'t need motivation. Just start.|The hardest part is starting. You can do it!|Few minutes from now, you\'ll be glad you started.'**
  String get notificationProgressNotStartedDuration;

  /// No description provided for @notificationScheduleCustomEveryDays.
  ///
  /// In en, this message translates to:
  /// **'Custom cadence: every {days} days. Today is one of your slots.|Every {days} days rhythm. Today is a scheduled day.|Your {days}-day cycle aligns today. Time to act.|Custom schedule says: today is this habit\'s day. Use your slot!|This habit runs every {days} days. You\'re due right now.|Today is part of this habit\'s rhythm. Honor the pattern.'**
  String notificationScheduleCustomEveryDays(Object days);

  /// No description provided for @notificationScheduleDaily.
  ///
  /// In en, this message translates to:
  /// **'Your daily anchor awaits. Lock it in.|Daily window is open. Step through it.|Your daily practice builds quietly. But it builds.|This is your daily habit call. Respond to it!'**
  String get notificationScheduleDaily;

  /// No description provided for @notificationScheduleMonthlyAtRisk.
  ///
  /// In en, this message translates to:
  /// **'You need {remaining} more this month ({completed}/{target} done). Skipping today puts your target at risk.|{remaining} to go this month ({completed}/{target}). Today protects your progress.|Your monthly goal ({completed}/{target}) is still possible. Today is a key move.|{completed}/{target} for the month. Don\'t let today be the gap.|{remaining} needed this month ({completed}/{target}). One session at a time stays on track.|Monthly target within reach ({completed}/{target}). Today keeps the door open.'**
  String notificationScheduleMonthlyAtRisk(
    Object completed,
    Object remaining,
    Object target,
  );

  /// No description provided for @notificationScheduleMonthlyImpossible.
  ///
  /// In en, this message translates to:
  /// **'This month\'s target won\'t be met ({completed}/{target}). Use the remaining days for practice, not pressure.|The monthly number is out of reach ({completed}/{target}). But habits are built in the gaps, not just the goals.|Target unreachable this month ({completed}/{target}). Every attempt still rewires the loop.|{completed}/{target} this month. The goal won\'t align — but the habit still counts.|This month\'s target exceeded your available days ({completed}/{target}). Adjust and keep moving.'**
  String notificationScheduleMonthlyImpossible(Object completed, Object target);

  /// No description provided for @notificationScheduleMonthlyOneLeft.
  ///
  /// In en, this message translates to:
  /// **'One more completion this month and you hit your target ({completed}/{target}).|One more this month hits {target} ({completed} done). This is your closing move.|You\'re one session from your monthly goal ({completed}/{target}). Seal it.|Monthly target needs one final completion ({completed}/{target}). Today can be that day.|One more and you\'re at {target} for the month ({completed} done). Finish what you started.|Your monthly goal is one away ({completed}/{target}). That\'s a single session.'**
  String notificationScheduleMonthlyOneLeft(Object completed, Object target);

  /// No description provided for @notificationScheduleMonthlyReached.
  ///
  /// In en, this message translates to:
  /// **'Monthly target already reached ({completed}/{target}). Extra rep, extra momentum.|You\'ve nailed your monthly goal ({completed}/{target}). This is elite consistency.|Monthly target: done ({completed}/{target}). Everything now is exponential growth.|Monthly goal already crushed ({completed}/{target}). Bonus reps deepen the groove.'**
  String notificationScheduleMonthlyReached(Object completed, Object target);

  /// No description provided for @notificationScheduleMonthlyRemaining.
  ///
  /// In en, this message translates to:
  /// **'You need {remaining} more this month to reach {target}.|{remaining} sessions left this month to hit {target}. Consistent pacing wins.|You need {remaining} more for your monthly goal of {target}. Each one builds.|Monthly target: {remaining} of {target} remaining. You have time — use it wisely.|{remaining} to go this month for {target}. Small, steady actions close the gap.|Your monthly number is {target} with {remaining} left. Today moves the goal forward.'**
  String notificationScheduleMonthlyRemaining(Object remaining, Object target);

  /// No description provided for @notificationScheduleWeeklyAtRisk.
  ///
  /// In en, this message translates to:
  /// **'You need {remaining} more this week ({completed}/{target} done). If you skip today, your goal gets much harder.|You need {remaining} more this week ({completed}/{target}). Today keeps it manageable.|{remaining} to go this week ({completed}/{target}). Skipping today adds pressure.|Your weekly target ({completed}/{target}) is still reachable. Today is a leverage point.|{completed}/{target} for the week. One today keeps your goal on track.|{remaining} remaining this week ({completed}/{target}). Today is your best move.'**
  String notificationScheduleWeeklyAtRisk(
    Object completed,
    Object remaining,
    Object target,
  );

  /// No description provided for @notificationScheduleWeeklyImpossible.
  ///
  /// In en, this message translates to:
  /// **'This week\'s target is out of reach ({completed}/{target}). Still, every rep builds for next week.|Goal won\'t be met this week ({completed}/{target}). But unfinished weeks teach us what to adjust.|The weekly number won\'t align ({completed}/{target}). Do it anyway — consistency ignores the scoreboard.|Target missed this week ({completed}/{target}). Each attempt still strengthens the habit loop.|{completed}/{target} this week. The goal is out of range — but the habit isn\'t.'**
  String notificationScheduleWeeklyImpossible(Object completed, Object target);

  /// No description provided for @notificationScheduleWeeklyOneLeft.
  ///
  /// In en, this message translates to:
  /// **'One more completion this week and you hit your target ({completed}/{target}).|One more this week and you\'re at {target} ({completed} done). Close the loop.|You\'re one session away from your weekly goal ({completed}/{target}). Make it count.|This week\'s target needs just one more ({completed}/{target}). You can close it now.|One more completion stands between you and {target} this week ({completed} done).|Weekly goal within reach: one more ({completed}/{target}). That\'s just today.'**
  String notificationScheduleWeeklyOneLeft(Object completed, Object target);

  /// No description provided for @notificationScheduleWeeklyReached.
  ///
  /// In en, this message translates to:
  /// **'Weekly target already reached ({completed}/{target}). This is bonus consistency.|You hit your weekly goal ({completed}/{target}). Everything extra is a win.|Weekly target: achieved ({completed}/{target}). Bonus reps build elite habits.|{completed}/{target} for the week. You\'re above and beyond.|Weekly goal already met ({completed}/{target}). You\'re operating at a higher level.|You\'ve done your weekly target ({completed}/{target}). Consistency is now surplus.'**
  String notificationScheduleWeeklyReached(Object completed, Object target);

  /// No description provided for @notificationScheduleWeeklyRemaining.
  ///
  /// In en, this message translates to:
  /// **'You need {remaining} more this week to reach {target}.|{remaining} to go for weekly target of {target}. Steady pacing works.|You need {remaining} more this week. Today is a great time to start one.|Weekly goal: {remaining} remaining of {target}. Spread the effort.|{remaining} sessions left to hit {target} this week. Each one matters equally.|Your weekly target is {target}, with {remaining} to go. One step at a time.'**
  String notificationScheduleWeeklyRemaining(Object remaining, Object target);

  /// No description provided for @notifications.
  ///
  /// In en, this message translates to:
  /// **'Notifications'**
  String get notifications;

  /// No description provided for @notificationsAreDisabled.
  ///
  /// In en, this message translates to:
  /// **'Notifications are disabled'**
  String get notificationsAreDisabled;

  /// No description provided for @notificationsOffDialogDesc.
  ///
  /// In en, this message translates to:
  /// **'Turn on notifications to receive reminders for this habit.'**
  String get notificationsOffDialogDesc;

  /// No description provided for @turnOn.
  ///
  /// In en, this message translates to:
  /// **'Turn on'**
  String get turnOn;

  /// No description provided for @now.
  ///
  /// In en, this message translates to:
  /// **'Now'**
  String get now;

  /// No description provided for @numberOfDaysInARowYouHaveCompletedAllYourHabits.
  ///
  /// In en, this message translates to:
  /// **'Number of days in a row you have completed all your habits.'**
  String get numberOfDaysInARowYouHaveCompletedAllYourHabits;

  /// No description provided for @onlyVisibleOnDailyPlanEnableColorfulModeInSettingsToShowOnCompletion.
  ///
  /// In en, this message translates to:
  /// **'Only visible on Daily plan. Enable \'Colorful\' mode in Settings to show on completion.'**
  String
  get onlyVisibleOnDailyPlanEnableColorfulModeInSettingsToShowOnCompletion;

  /// No description provided for @optOut.
  ///
  /// In en, this message translates to:
  /// **'Opt out'**
  String get optOut;

  /// No description provided for @optionalHabit.
  ///
  /// In en, this message translates to:
  /// **'Optional habit'**
  String get optionalHabit;

  /// No description provided for @optionalHabits.
  ///
  /// In en, this message translates to:
  /// **'Optional habits'**
  String get optionalHabits;

  /// No description provided for @orToChangeLabel.
  ///
  /// In en, this message translates to:
  /// **'or the amount label'**
  String get orToChangeLabel;

  /// No description provided for @otherHabits.
  ///
  /// In en, this message translates to:
  /// **'Other habits'**
  String get otherHabits;

  /// No description provided for @passphrase.
  ///
  /// In en, this message translates to:
  /// **'Passphrase'**
  String get passphrase;

  /// No description provided for @perfectDaysStreak.
  ///
  /// In en, this message translates to:
  /// **'Perfect days streak'**
  String get perfectDaysStreak;

  /// No description provided for @preparingBackupName.
  ///
  /// In en, this message translates to:
  /// **'Preparing backup name...'**
  String get preparingBackupName;

  /// No description provided for @profile.
  ///
  /// In en, this message translates to:
  /// **'Profile'**
  String get profile;

  /// No description provided for @reorderingCategoriesBasedOnTime.
  ///
  /// In en, this message translates to:
  /// **'Reordering categories based on time'**
  String get reorderingCategoriesBasedOnTime;

  /// No description provided for @reset.
  ///
  /// In en, this message translates to:
  /// **'Reset'**
  String get reset;

  /// No description provided for @resetChanges.
  ///
  /// In en, this message translates to:
  /// **'Reset changes?'**
  String get resetChanges;

  /// No description provided for @sat.
  ///
  /// In en, this message translates to:
  /// **'Sat'**
  String get sat;

  /// No description provided for @satoshi.
  ///
  /// In en, this message translates to:
  /// **'Satoshi'**
  String get satoshi;

  /// No description provided for @save.
  ///
  /// In en, this message translates to:
  /// **'Save'**
  String get save;

  /// No description provided for @saveChanges.
  ///
  /// In en, this message translates to:
  /// **'Save Changes'**
  String get saveChanges;

  /// No description provided for @schedulingAndAlerts.
  ///
  /// In en, this message translates to:
  /// **'Scheduling and Alerts'**
  String get schedulingAndAlerts;

  /// No description provided for @schedulingFallbackToAll.
  ///
  /// In en, this message translates to:
  /// **'Scheduling fallback to \'All\''**
  String get schedulingFallbackToAll;

  /// No description provided for @selectAColorPaletteForYourInterface.
  ///
  /// In en, this message translates to:
  /// **'Select a color palette for your interface'**
  String get selectAColorPaletteForYourInterface;

  /// No description provided for @selectHabitColor.
  ///
  /// In en, this message translates to:
  /// **'Select habit color'**
  String get selectHabitColor;

  /// No description provided for @selectHabitTime.
  ///
  /// In en, this message translates to:
  /// **'SELECT HABIT TIME:'**
  String get selectHabitTime;

  /// No description provided for @selectTime.
  ///
  /// In en, this message translates to:
  /// **'Select Time'**
  String get selectTime;

  /// No description provided for @selectTimeInterval.
  ///
  /// In en, this message translates to:
  /// **'Select time interval'**
  String get selectTimeInterval;

  /// No description provided for @selected.
  ///
  /// In en, this message translates to:
  /// **'Selected'**
  String get selected;

  /// No description provided for @setAmountLabel.
  ///
  /// In en, this message translates to:
  /// **'Set amount label'**
  String get setAmountLabel;

  /// No description provided for @setDuration.
  ///
  /// In en, this message translates to:
  /// **'Set duration'**
  String get setDuration;

  /// No description provided for @setNotificationTime.
  ///
  /// In en, this message translates to:
  /// **'Set notification time'**
  String get setNotificationTime;

  /// No description provided for @setPassphrase.
  ///
  /// In en, this message translates to:
  /// **'Set Passphrase'**
  String get setPassphrase;

  /// No description provided for @setSchedule.
  ///
  /// In en, this message translates to:
  /// **'Set Schedule'**
  String get setSchedule;

  /// No description provided for @settings.
  ///
  /// In en, this message translates to:
  /// **'Settings'**
  String get settings;

  /// No description provided for @signinFirstError.
  ///
  /// In en, this message translates to:
  /// **'Sign-in first Error'**
  String get signinFirstError;

  /// No description provided for @skip.
  ///
  /// In en, this message translates to:
  /// **'Skip'**
  String get skip;

  /// No description provided for @skippedHabitFoundHabitsskippedTotal.
  ///
  /// In en, this message translates to:
  /// **'Skipped habit found, {habitsSkipped} total'**
  String skippedHabitFoundHabitsskippedTotal(Object habitsSkipped);

  /// No description provided for @skippingHabitNotAllowedHabitDayBeforeSkipped.
  ///
  /// In en, this message translates to:
  /// **'Skipping habit not allowed, habit day before skipped'**
  String get skippingHabitNotAllowedHabitDayBeforeSkipped;

  /// No description provided for @startTime.
  ///
  /// In en, this message translates to:
  /// **'Start time'**
  String get startTime;

  /// No description provided for @stats.
  ///
  /// In en, this message translates to:
  /// **'Stats'**
  String get stats;

  /// No description provided for @subscriptions.
  ///
  /// In en, this message translates to:
  /// **'Subscriptions'**
  String get subscriptions;

  /// No description provided for @sun.
  ///
  /// In en, this message translates to:
  /// **'Sun'**
  String get sun;

  /// No description provided for @syncErrorErrormessage.
  ///
  /// In en, this message translates to:
  /// **'Sync error: {errorMessage}'**
  String syncErrorErrormessage(Object errorMessage);

  /// No description provided for @syncNow.
  ///
  /// In en, this message translates to:
  /// **'Sync Now'**
  String get syncNow;

  /// No description provided for @syncing.
  ///
  /// In en, this message translates to:
  /// **'Syncing...'**
  String get syncing;

  /// No description provided for @syncingProgressmessage.
  ///
  /// In en, this message translates to:
  /// **'Syncing: {progressMessage}'**
  String syncingProgressmessage(Object progressMessage);

  /// No description provided for @tappedAmount.
  ///
  /// In en, this message translates to:
  /// **'Tapped amount'**
  String get tappedAmount;

  /// No description provided for @tappedDuration.
  ///
  /// In en, this message translates to:
  /// **'Tapped duration'**
  String get tappedDuration;

  /// No description provided for @thisAmountLabelWillBeRemoved.
  ///
  /// In en, this message translates to:
  /// **'This amount label will be removed.'**
  String get thisAmountLabelWillBeRemoved;

  /// No description provided for @thisLabelCantBeDeleted.
  ///
  /// In en, this message translates to:
  /// **'This label can\'t be deleted'**
  String get thisLabelCantBeDeleted;

  /// No description provided for @thisNotificationCantBeDeleted.
  ///
  /// In en, this message translates to:
  /// **'This notification can\'t be deleted'**
  String get thisNotificationCantBeDeleted;

  /// No description provided for @thisNotificationTimeWillBeRemoved.
  ///
  /// In en, this message translates to:
  /// **'This notification time will be removed.'**
  String get thisNotificationTimeWillBeRemoved;

  /// No description provided for @thisPassphraseIsUsedForYourDataEncryptionSaveItSecurelyYouWillUseItAgainWhenGettingYourDataOnOtherDevices.
  ///
  /// In en, this message translates to:
  /// **'This passphrase is used for your data encryption. Save it securely, you will use it again when getting your data on other devices.'**
  String
  get thisPassphraseIsUsedForYourDataEncryptionSaveItSecurelyYouWillUseItAgainWhenGettingYourDataOnOtherDevices;

  /// No description provided for @thisReminderWillTriggerOnlyOnScheduledHabitDays.
  ///
  /// In en, this message translates to:
  /// **'This reminder will trigger only on scheduled habit days.'**
  String get thisReminderWillTriggerOnlyOnScheduledHabitDays;

  /// No description provided for @thu.
  ///
  /// In en, this message translates to:
  /// **'Thu'**
  String get thu;

  /// No description provided for @time.
  ///
  /// In en, this message translates to:
  /// **'Time'**
  String get time;

  /// No description provided for @times.
  ///
  /// In en, this message translates to:
  /// **'times'**
  String get times;

  /// No description provided for @step.
  ///
  /// In en, this message translates to:
  /// **'step'**
  String get step;

  /// No description provided for @steps.
  ///
  /// In en, this message translates to:
  /// **'steps'**
  String get steps;

  /// No description provided for @glass.
  ///
  /// In en, this message translates to:
  /// **'glass'**
  String get glass;

  /// No description provided for @glasses.
  ///
  /// In en, this message translates to:
  /// **'glasses'**
  String get glasses;

  /// No description provided for @page.
  ///
  /// In en, this message translates to:
  /// **'page'**
  String get page;

  /// No description provided for @pages.
  ///
  /// In en, this message translates to:
  /// **'pages'**
  String get pages;

  /// No description provided for @dl.
  ///
  /// In en, this message translates to:
  /// **'dl'**
  String get dl;

  /// No description provided for @km.
  ///
  /// In en, this message translates to:
  /// **'km'**
  String get km;

  /// No description provided for @meal.
  ///
  /// In en, this message translates to:
  /// **'meal'**
  String get meal;

  /// No description provided for @meals.
  ///
  /// In en, this message translates to:
  /// **'meals'**
  String get meals;

  /// No description provided for @to.
  ///
  /// In en, this message translates to:
  /// **'To'**
  String get to;

  /// No description provided for @toReceiveRemindersPleaseEnableNotificationPermissionsForHabitt.
  ///
  /// In en, this message translates to:
  /// **'To receive reminders, please enable notification permissions for Habitt.'**
  String get toReceiveRemindersPleaseEnableNotificationPermissionsForHabitt;

  /// No description provided for @toUseHabitRemindersEnableNotificationsInYourDeviceSettings.
  ///
  /// In en, this message translates to:
  /// **'To use habit reminders, enable notifications in your device settings.'**
  String get toUseHabitRemindersEnableNotificationsInYourDeviceSettings;

  /// No description provided for @tue.
  ///
  /// In en, this message translates to:
  /// **'Tue'**
  String get tue;

  /// No description provided for @unknown.
  ///
  /// In en, this message translates to:
  /// **'Unknown'**
  String get unknown;

  /// No description provided for @uploadingBackupToCloud.
  ///
  /// In en, this message translates to:
  /// **'Uploading backup to cloud!'**
  String get uploadingBackupToCloud;

  /// No description provided for @useYourGoogleDriveToBackupEncryptedAppData.
  ///
  /// In en, this message translates to:
  /// **'Use your google drive to backup encrypted app data'**
  String get useYourGoogleDriveToBackupEncryptedAppData;

  /// No description provided for @wed.
  ///
  /// In en, this message translates to:
  /// **'Wed'**
  String get wed;

  /// No description provided for @welcomeBack.
  ///
  /// In en, this message translates to:
  /// **'Welcome back'**
  String get welcomeBack;

  /// No description provided for @welcomeToHabitt.
  ///
  /// In en, this message translates to:
  /// **'Welcome to Habitt.'**
  String get welcomeToHabitt;

  /// No description provided for @whatAreYouCountingForThisHabit.
  ///
  /// In en, this message translates to:
  /// **'What are you counting for this habit?'**
  String get whatAreYouCountingForThisHabit;

  /// No description provided for @whatShouldWeCallYou.
  ///
  /// In en, this message translates to:
  /// **'What should we call you?'**
  String get whatShouldWeCallYou;

  /// No description provided for @whatsUp.
  ///
  /// In en, this message translates to:
  /// **'What\'s up'**
  String get whatsUp;

  /// No description provided for @wrapUp.
  ///
  /// In en, this message translates to:
  /// **'Wrap up'**
  String get wrapUp;

  /// No description provided for @wrapUpReflectionHowDidYourHabitsGoToday.
  ///
  /// In en, this message translates to:
  /// **'Wrap up reflection: How did your habits go today?'**
  String get wrapUpReflectionHowDidYourHabitsGoToday;

  /// No description provided for @youAreCurrentlyNotConnectedToYourGoogleAccount.
  ///
  /// In en, this message translates to:
  /// **'You are currently not connected to your Google account.'**
  String get youAreCurrentlyNotConnectedToYourGoogleAccount;

  /// No description provided for @youCanPressNumberAbove.
  ///
  /// In en, this message translates to:
  /// **'You can also press the number above to change {type}'**
  String youCanPressNumberAbove(Object type);

  /// No description provided for @youHaveUnsavedChangesAreYouSureYouWantToGoBackAndDiscardThem.
  ///
  /// In en, this message translates to:
  /// **'You have unsaved changes. Are you sure you want to go back and discard them?'**
  String get youHaveUnsavedChangesAreYouSureYouWantToGoBackAndDiscardThem;

  /// No description provided for @youHaventAddedAnyHabitsYet.
  ///
  /// In en, this message translates to:
  /// **'You haven’t added any habits yet'**
  String get youHaventAddedAnyHabitsYet;

  /// No description provided for @youWillUseThisPassphraseToDecryptYourDataWhenImportingIt.
  ///
  /// In en, this message translates to:
  /// **'You will use this passphrase to decrypt your data when importing it.'**
  String get youWillUseThisPassphraseToDecryptYourDataWhenImportingIt;

  /// No description provided for @yourName.
  ///
  /// In en, this message translates to:
  /// **'Your name'**
  String get yourName;

  /// No description provided for @gettingConsistantMakeNonOptional.
  ///
  /// In en, this message translates to:
  /// **'You\'re getting really consistent with this habit. Consider not making it optional to push yourself a bit more. Do you want to update this habit now?'**
  String get gettingConsistantMakeNonOptional;

  /// No description provided for @enjoyAllBenefits.
  ///
  /// In en, this message translates to:
  /// **'Enjoy all the benefits of the app'**
  String get enjoyAllBenefits;

  /// No description provided for @rateUs.
  ///
  /// In en, this message translates to:
  /// **'Rate us'**
  String get rateUs;

  /// No description provided for @reportBug.
  ///
  /// In en, this message translates to:
  /// **'Report a bug'**
  String get reportBug;

  /// No description provided for @leaveFeedback.
  ///
  /// In en, this message translates to:
  /// **'Leave feedback'**
  String get leaveFeedback;

  /// No description provided for @termsOfService.
  ///
  /// In en, this message translates to:
  /// **'Terms of Service'**
  String get termsOfService;

  /// No description provided for @privacyPolicy.
  ///
  /// In en, this message translates to:
  /// **'Privacy Policy'**
  String get privacyPolicy;

  /// Button label, half width: one word, at most 12 characters
  ///
  /// In en, this message translates to:
  /// **'Log out'**
  String get logOut;

  /// No description provided for @backupAndSync.
  ///
  /// In en, this message translates to:
  /// **'Backup & Sync'**
  String get backupAndSync;

  /// No description provided for @lastSynced.
  ///
  /// In en, this message translates to:
  /// **'Last synced: {lastSynced}'**
  String lastSynced(Object lastSynced);

  /// No description provided for @changeHabitTimesInPeriodWarning.
  ///
  /// In en, this message translates to:
  /// **'Changing the amount of times habit appears in a {period} will clear selected days'**
  String changeHabitTimesInPeriodWarning(Object period);

  /// No description provided for @habitDetails.
  ///
  /// In en, this message translates to:
  /// **'Habit details'**
  String get habitDetails;

  /// No description provided for @deleteHabit.
  ///
  /// In en, this message translates to:
  /// **'Delete habit'**
  String get deleteHabit;

  /// No description provided for @markAsComplete.
  ///
  /// In en, this message translates to:
  /// **'Mark as complete'**
  String get markAsComplete;

  /// No description provided for @habitNotFound.
  ///
  /// In en, this message translates to:
  /// **'Habit not found'**
  String get habitNotFound;

  /// No description provided for @strength.
  ///
  /// In en, this message translates to:
  /// **'Strength'**
  String get strength;

  /// No description provided for @skipped.
  ///
  /// In en, this message translates to:
  /// **'Skipped'**
  String get skipped;

  /// No description provided for @streak.
  ///
  /// In en, this message translates to:
  /// **'Streak'**
  String get streak;

  /// No description provided for @currentStreak.
  ///
  /// In en, this message translates to:
  /// **'Current streak'**
  String get currentStreak;

  /// No description provided for @longestStreak.
  ///
  /// In en, this message translates to:
  /// **'Longest streak'**
  String get longestStreak;

  /// No description provided for @day.
  ///
  /// In en, this message translates to:
  /// **'day'**
  String get day;

  /// No description provided for @days.
  ///
  /// In en, this message translates to:
  /// **'days'**
  String get days;

  /// No description provided for @completionRate.
  ///
  /// In en, this message translates to:
  /// **'Completion rate'**
  String get completionRate;

  /// No description provided for @completionRatio.
  ///
  /// In en, this message translates to:
  /// **'Completion ratio'**
  String get completionRatio;

  /// No description provided for @last7Days.
  ///
  /// In en, this message translates to:
  /// **'Last 7 days'**
  String get last7Days;

  /// No description provided for @consistency.
  ///
  /// In en, this message translates to:
  /// **'Consistency'**
  String get consistency;

  /// No description provided for @yourActivityOverTime.
  ///
  /// In en, this message translates to:
  /// **'Your Activity Over Time'**
  String get yourActivityOverTime;

  /// No description provided for @less.
  ///
  /// In en, this message translates to:
  /// **'Less'**
  String get less;

  /// No description provided for @more.
  ///
  /// In en, this message translates to:
  /// **'More'**
  String get more;

  /// No description provided for @allHabits.
  ///
  /// In en, this message translates to:
  /// **'All habits'**
  String get allHabits;

  /// No description provided for @isScheduledToday.
  ///
  /// In en, this message translates to:
  /// **'Scheduled today'**
  String get isScheduledToday;

  /// No description provided for @time2.
  ///
  /// In en, this message translates to:
  /// **'Time'**
  String get time2;

  /// No description provided for @chooseIcon.
  ///
  /// In en, this message translates to:
  /// **'Choose icon'**
  String get chooseIcon;

  /// No description provided for @schedule.
  ///
  /// In en, this message translates to:
  /// **'Schedule'**
  String get schedule;

  /// No description provided for @habitType.
  ///
  /// In en, this message translates to:
  /// **'Habit type'**
  String get habitType;

  /// No description provided for @select.
  ///
  /// In en, this message translates to:
  /// **'Select'**
  String get select;

  /// No description provided for @repeatEvery.
  ///
  /// In en, this message translates to:
  /// **'Repeat every:'**
  String get repeatEvery;

  /// No description provided for @habitWillAppear.
  ///
  /// In en, this message translates to:
  /// **'This habit will appear every {days}. {dayLabel} starting from today'**
  String habitWillAppear(Object dayLabel, Object days);

  /// No description provided for @language.
  ///
  /// In en, this message translates to:
  /// **'Language'**
  String get language;

  /// No description provided for @chooseAppLanguage.
  ///
  /// In en, this message translates to:
  /// **'Choose app language'**
  String get chooseAppLanguage;

  /// No description provided for @appearance.
  ///
  /// In en, this message translates to:
  /// **'Appearance'**
  String get appearance;

  /// No description provided for @mode.
  ///
  /// In en, this message translates to:
  /// **'Mode'**
  String get mode;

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

  /// No description provided for @system.
  ///
  /// In en, this message translates to:
  /// **'System'**
  String get system;

  /// No description provided for @preferences.
  ///
  /// In en, this message translates to:
  /// **'Preferences'**
  String get preferences;

  /// No description provided for @allNotifications.
  ///
  /// In en, this message translates to:
  /// **'All notifications'**
  String get allNotifications;

  /// No description provided for @habitNotifications.
  ///
  /// In en, this message translates to:
  /// **'Habit notifications'**
  String get habitNotifications;

  /// No description provided for @notificationSettings.
  ///
  /// In en, this message translates to:
  /// **'Notification settings'**
  String get notificationSettings;

  /// No description provided for @dailyReminders.
  ///
  /// In en, this message translates to:
  /// **'Daily reminders'**
  String get dailyReminders;

  /// No description provided for @next.
  ///
  /// In en, this message translates to:
  /// **'Next'**
  String get next;

  /// No description provided for @findALanguage.
  ///
  /// In en, this message translates to:
  /// **'Find a language'**
  String get findALanguage;

  /// No description provided for @noLanguagesFound.
  ///
  /// In en, this message translates to:
  /// **'No languages found'**
  String get noLanguagesFound;

  /// No description provided for @chooseLanguage.
  ///
  /// In en, this message translates to:
  /// **'Choose language'**
  String get chooseLanguage;

  /// No description provided for @weekly.
  ///
  /// In en, this message translates to:
  /// **'Weekly'**
  String get weekly;

  /// No description provided for @week.
  ///
  /// In en, this message translates to:
  /// **'week'**
  String get week;

  /// No description provided for @timesPerWeek.
  ///
  /// In en, this message translates to:
  /// **'Times per week:'**
  String get timesPerWeek;

  /// No description provided for @timesPerMonth.
  ///
  /// In en, this message translates to:
  /// **'Times per month:'**
  String get timesPerMonth;

  /// No description provided for @monthly.
  ///
  /// In en, this message translates to:
  /// **'Monthly'**
  String get monthly;

  /// No description provided for @month.
  ///
  /// In en, this message translates to:
  /// **'month'**
  String get month;

  /// No description provided for @habitWillAppearWeekly.
  ///
  /// In en, this message translates to:
  /// **'This habit will appear {amount} {label} per week until completed'**
  String habitWillAppearWeekly(Object amount, Object label);

  /// No description provided for @habitWillAppearMonthly.
  ///
  /// In en, this message translates to:
  /// **'This habit will appear {amount} {label} per month until completed'**
  String habitWillAppearMonthly(Object amount, Object label);

  /// No description provided for @selectDaysForHabit.
  ///
  /// In en, this message translates to:
  /// **'Select days for this habit:'**
  String get selectDaysForHabit;

  /// No description provided for @leaveUnselected.
  ///
  /// In en, this message translates to:
  /// **'Leave unselected if you want the habit too appear every day of the {period} until goals are met'**
  String leaveUnselected(Object period);

  /// No description provided for @month2.
  ///
  /// In en, this message translates to:
  /// **'month'**
  String get month2;

  /// No description provided for @week2.
  ///
  /// In en, this message translates to:
  /// **'week'**
  String get week2;

  /// No description provided for @target.
  ///
  /// In en, this message translates to:
  /// **'Target'**
  String get target;

  /// No description provided for @name.
  ///
  /// In en, this message translates to:
  /// **'Name'**
  String get name;

  /// No description provided for @uploadPhoto.
  ///
  /// In en, this message translates to:
  /// **'Upload photo'**
  String get uploadPhoto;

  /// No description provided for @profileDetails.
  ///
  /// In en, this message translates to:
  /// **'Profile details'**
  String get profileDetails;

  /// No description provided for @email.
  ///
  /// In en, this message translates to:
  /// **'Email'**
  String get email;

  /// No description provided for @yourUsername.
  ///
  /// In en, this message translates to:
  /// **'Your username'**
  String get yourUsername;

  /// No description provided for @youreDoingGreat.
  ///
  /// In en, this message translates to:
  /// **'You\'re doing really great!'**
  String get youreDoingGreat;

  /// No description provided for @getStarted.
  ///
  /// In en, this message translates to:
  /// **'Get started'**
  String get getStarted;

  /// No description provided for @autoBackup.
  ///
  /// In en, this message translates to:
  /// **'Auto sync and backup'**
  String get autoBackup;

  /// No description provided for @backUpNow.
  ///
  /// In en, this message translates to:
  /// **'Back up now'**
  String get backUpNow;

  /// No description provided for @restoreFromBackup.
  ///
  /// In en, this message translates to:
  /// **'Restore from backup'**
  String get restoreFromBackup;

  /// No description provided for @signInWithGoogle.
  ///
  /// In en, this message translates to:
  /// **'Sign in with Google'**
  String get signInWithGoogle;

  /// No description provided for @keepHabitsSafe.
  ///
  /// In en, this message translates to:
  /// **'Keep your habits and progress safe'**
  String get keepHabitsSafe;

  /// No description provided for @neverBackedUp.
  ///
  /// In en, this message translates to:
  /// **'Never'**
  String get neverBackedUp;

  /// No description provided for @migrateToSeamlessSync.
  ///
  /// In en, this message translates to:
  /// **'Migrate to seamless sync'**
  String get migrateToSeamlessSync;

  /// No description provided for @legacyBackupDescription.
  ///
  /// In en, this message translates to:
  /// **'Your backup uses an old passphrase. Enter it once to switch to seamless, password-free sync — you won\'t need it again.'**
  String get legacyBackupDescription;

  /// No description provided for @migrate.
  ///
  /// In en, this message translates to:
  /// **'Migrate'**
  String get migrate;

  /// No description provided for @enterOldPassphrase.
  ///
  /// In en, this message translates to:
  /// **'Enter old passphrase'**
  String get enterOldPassphrase;

  /// No description provided for @syncFailed.
  ///
  /// In en, this message translates to:
  /// **'Sync failed'**
  String get syncFailed;

  /// No description provided for @disconnectGoogle.
  ///
  /// In en, this message translates to:
  /// **'Disconnect Google'**
  String get disconnectGoogle;

  /// No description provided for @restoreWithDeltasTitle.
  ///
  /// In en, this message translates to:
  /// **'Include recent changes?'**
  String get restoreWithDeltasTitle;

  /// No description provided for @restoreWithDeltasDesc.
  ///
  /// In en, this message translates to:
  /// **'Changes made after this backup exist on your Drive. You can include them on top of the restored backup, or restore the backup as-is.'**
  String get restoreWithDeltasDesc;

  /// No description provided for @restoreWithDeltasInclude.
  ///
  /// In en, this message translates to:
  /// **'Include changes'**
  String get restoreWithDeltasInclude;

  /// No description provided for @restoreWithDeltasSkip.
  ///
  /// In en, this message translates to:
  /// **'Restore only'**
  String get restoreWithDeltasSkip;

  /// No description provided for @restoreConfirmTitle.
  ///
  /// In en, this message translates to:
  /// **'Restore from backup?'**
  String get restoreConfirmTitle;

  /// No description provided for @restoreConfirmDesc.
  ///
  /// In en, this message translates to:
  /// **'Your data will be completely replaced with this backup. Everything you\'ve tracked since this backup was made will be lost. This cannot be undone.'**
  String get restoreConfirmDesc;

  /// No description provided for @restoreConfirmDescription.
  ///
  /// In en, this message translates to:
  /// **'This will merge the cloud backup with your local data. Any conflicts will be resolved using the most recent changes.'**
  String get restoreConfirmDescription;

  /// No description provided for @restoreBackup.
  ///
  /// In en, this message translates to:
  /// **'Restore'**
  String get restoreBackup;

  /// No description provided for @restore.
  ///
  /// In en, this message translates to:
  /// **'Restore'**
  String get restore;

  /// No description provided for @backupHistory.
  ///
  /// In en, this message translates to:
  /// **'Backup history'**
  String get backupHistory;

  /// No description provided for @noBackupsFound.
  ///
  /// In en, this message translates to:
  /// **'No backups found'**
  String get noBackupsFound;

  /// No description provided for @backupDateToday.
  ///
  /// In en, this message translates to:
  /// **'Today at {time}'**
  String backupDateToday(Object time);

  /// No description provided for @backupDateYesterday.
  ///
  /// In en, this message translates to:
  /// **'Yesterday at {time}'**
  String backupDateYesterday(Object time);

  /// No description provided for @backupDateOther.
  ///
  /// In en, this message translates to:
  /// **'{month} {day} at {time}'**
  String backupDateOther(Object month, Object day, Object time);

  /// No description provided for @monthJan.
  ///
  /// In en, this message translates to:
  /// **'Jan'**
  String get monthJan;

  /// No description provided for @monthFeb.
  ///
  /// In en, this message translates to:
  /// **'Feb'**
  String get monthFeb;

  /// No description provided for @monthMar.
  ///
  /// In en, this message translates to:
  /// **'Mar'**
  String get monthMar;

  /// No description provided for @monthApr.
  ///
  /// In en, this message translates to:
  /// **'Apr'**
  String get monthApr;

  /// No description provided for @monthMay.
  ///
  /// In en, this message translates to:
  /// **'May'**
  String get monthMay;

  /// No description provided for @monthJun.
  ///
  /// In en, this message translates to:
  /// **'Jun'**
  String get monthJun;

  /// No description provided for @monthJul.
  ///
  /// In en, this message translates to:
  /// **'Jul'**
  String get monthJul;

  /// No description provided for @monthAug.
  ///
  /// In en, this message translates to:
  /// **'Aug'**
  String get monthAug;

  /// No description provided for @monthSep.
  ///
  /// In en, this message translates to:
  /// **'Sep'**
  String get monthSep;

  /// No description provided for @monthOct.
  ///
  /// In en, this message translates to:
  /// **'Oct'**
  String get monthOct;

  /// No description provided for @monthNov.
  ///
  /// In en, this message translates to:
  /// **'Nov'**
  String get monthNov;

  /// No description provided for @monthDec.
  ///
  /// In en, this message translates to:
  /// **'Dec'**
  String get monthDec;

  /// No description provided for @migrationFailed.
  ///
  /// In en, this message translates to:
  /// **'Migration failed. Check your passphrase.'**
  String get migrationFailed;

  /// No description provided for @pinProtection.
  ///
  /// In en, this message translates to:
  /// **'PIN protection'**
  String get pinProtection;

  /// No description provided for @setPinTitle.
  ///
  /// In en, this message translates to:
  /// **'Set a PIN'**
  String get setPinTitle;

  /// No description provided for @setPinDesc.
  ///
  /// In en, this message translates to:
  /// **'Create a passphrase or PIN (at least 4 characters) to add extra protection to your backup key.'**
  String get setPinDesc;

  /// No description provided for @setLocalPinDesc.
  ///
  /// In en, this message translates to:
  /// **'This PIN will be used to encrypt your local backups. Without it, your backup files cannot be decrypted.'**
  String get setLocalPinDesc;

  /// No description provided for @disablePinTitle.
  ///
  /// In en, this message translates to:
  /// **'Disable PIN'**
  String get disablePinTitle;

  /// No description provided for @disablePinDesc.
  ///
  /// In en, this message translates to:
  /// **'Enter your current PIN to remove PIN protection.'**
  String get disablePinDesc;

  /// No description provided for @unlockForSyncTitle.
  ///
  /// In en, this message translates to:
  /// **'Unlock backup'**
  String get unlockForSyncTitle;

  /// No description provided for @unlockForSyncDesc.
  ///
  /// In en, this message translates to:
  /// **'Enter your PIN to unlock backup access for this session.'**
  String get unlockForSyncDesc;

  /// No description provided for @pinHint.
  ///
  /// In en, this message translates to:
  /// **'Passphrase or PIN'**
  String get pinHint;

  /// No description provided for @pinTooShort.
  ///
  /// In en, this message translates to:
  /// **'Must be at least 4 characters'**
  String get pinTooShort;

  /// No description provided for @pinIncorrect.
  ///
  /// In en, this message translates to:
  /// **'Incorrect passphrase or PIN'**
  String get pinIncorrect;

  /// No description provided for @unlockAction.
  ///
  /// In en, this message translates to:
  /// **'Unlock'**
  String get unlockAction;

  /// No description provided for @disable.
  ///
  /// In en, this message translates to:
  /// **'Disable'**
  String get disable;

  /// No description provided for @forgotPassphrase.
  ///
  /// In en, this message translates to:
  /// **'Forgot your passphrase? Discard old backup'**
  String get forgotPassphrase;

  /// No description provided for @discardOldBackupTitle.
  ///
  /// In en, this message translates to:
  /// **'Discard old backup?'**
  String get discardOldBackupTitle;

  /// No description provided for @discardOldBackupDesc.
  ///
  /// In en, this message translates to:
  /// **'Your old encrypted backup will be permanently deleted from Google Drive and replaced with a fresh one. Your current local data is safe.'**
  String get discardOldBackupDesc;

  /// No description provided for @discardOldBackupConfirm.
  ///
  /// In en, this message translates to:
  /// **'Discard'**
  String get discardOldBackupConfirm;

  /// No description provided for @paywallUpgradeTo.
  ///
  /// In en, this message translates to:
  /// **'Support the project'**
  String get paywallUpgradeTo;

  /// No description provided for @paywallSupportUs.
  ///
  /// In en, this message translates to:
  /// **'No ads and no tracking. A one-time donation helps keep Habitt going.'**
  String get paywallSupportUs;

  /// No description provided for @paywallBestValue.
  ///
  /// In en, this message translates to:
  /// **'Best value'**
  String get paywallBestValue;

  /// No description provided for @paywallManageSubscription.
  ///
  /// In en, this message translates to:
  /// **'Manage'**
  String get paywallManageSubscription;

  /// No description provided for @currentPlan.
  ///
  /// In en, this message translates to:
  /// **'Current plan'**
  String get currentPlan;

  /// No description provided for @renewsOn.
  ///
  /// In en, this message translates to:
  /// **'Renews {date}'**
  String renewsOn(String date);

  /// No description provided for @paywallYearly.
  ///
  /// In en, this message translates to:
  /// **'Yearly'**
  String get paywallYearly;

  /// No description provided for @paywallMonthly.
  ///
  /// In en, this message translates to:
  /// **'Monthly'**
  String get paywallMonthly;

  /// No description provided for @paywallLifetime.
  ///
  /// In en, this message translates to:
  /// **'Lifetime'**
  String get paywallLifetime;

  /// No description provided for @paywallPerYear.
  ///
  /// In en, this message translates to:
  /// **'/ year'**
  String get paywallPerYear;

  /// No description provided for @paywallPerMonth.
  ///
  /// In en, this message translates to:
  /// **'/ month'**
  String get paywallPerMonth;

  /// No description provided for @paywallOneTimePurchase.
  ///
  /// In en, this message translates to:
  /// **'One-time purchase'**
  String get paywallOneTimePurchase;

  /// No description provided for @onboardingNameTitle.
  ///
  /// In en, this message translates to:
  /// **'What should we call you?'**
  String get onboardingNameTitle;

  /// No description provided for @onboardingNameSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Habitt greets you with it on your home screen.'**
  String get onboardingNameSubtitle;

  /// No description provided for @onboardingNamePrivacy.
  ///
  /// In en, this message translates to:
  /// **'Your name stays on your device. We never see it.'**
  String get onboardingNamePrivacy;

  /// A span of months, e.g. 'June to November'
  ///
  /// In en, this message translates to:
  /// **'{from} to {to}'**
  String insightsRange(String from, String to);

  /// Short line under the price on the monthly plan card, next to the lifetime card's 'One-time purchase'
  ///
  /// In en, this message translates to:
  /// **'Cancel anytime'**
  String get plusMonthlyDesc;

  /// No description provided for @paywallProductsUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t load plans. Please try again later.'**
  String get paywallProductsUnavailable;

  /// No description provided for @paywallRestorePurchases.
  ///
  /// In en, this message translates to:
  /// **'Restore purchases'**
  String get paywallRestorePurchases;

  /// No description provided for @premadeSectionWellnessSelfCare.
  ///
  /// In en, this message translates to:
  /// **'Wellness / Self-care'**
  String get premadeSectionWellnessSelfCare;

  /// No description provided for @premadeSectionHealthFitness.
  ///
  /// In en, this message translates to:
  /// **'Health & Fitness'**
  String get premadeSectionHealthFitness;

  /// No description provided for @premadeSectionProductivityGrowth.
  ///
  /// In en, this message translates to:
  /// **'Productivity & Growth'**
  String get premadeSectionProductivityGrowth;

  /// No description provided for @premadeHabitGoToBedEarly.
  ///
  /// In en, this message translates to:
  /// **'Go to bed early'**
  String get premadeHabitGoToBedEarly;

  /// No description provided for @premadeHabitBrushTeeth.
  ///
  /// In en, this message translates to:
  /// **'Brush teeth'**
  String get premadeHabitBrushTeeth;

  /// No description provided for @premadeHabitSkinCare.
  ///
  /// In en, this message translates to:
  /// **'Skin care'**
  String get premadeHabitSkinCare;

  /// No description provided for @premadeHabitWakeUpEarly.
  ///
  /// In en, this message translates to:
  /// **'Wake up early'**
  String get premadeHabitWakeUpEarly;

  /// No description provided for @premadeHabitShower.
  ///
  /// In en, this message translates to:
  /// **'Shower'**
  String get premadeHabitShower;

  /// No description provided for @premadeHabitRunning.
  ///
  /// In en, this message translates to:
  /// **'Running'**
  String get premadeHabitRunning;

  /// No description provided for @premadeHabitWalk.
  ///
  /// In en, this message translates to:
  /// **'Walk'**
  String get premadeHabitWalk;

  /// No description provided for @premadeHabitGym.
  ///
  /// In en, this message translates to:
  /// **'Gym'**
  String get premadeHabitGym;

  /// No description provided for @premadeHabitNutrition.
  ///
  /// In en, this message translates to:
  /// **'Nutrition'**
  String get premadeHabitNutrition;

  /// No description provided for @premadeHabitMedications.
  ///
  /// In en, this message translates to:
  /// **'Medications'**
  String get premadeHabitMedications;

  /// No description provided for @premadeHabitDrinkWater.
  ///
  /// In en, this message translates to:
  /// **'Drink water'**
  String get premadeHabitDrinkWater;

  /// No description provided for @premadeHabitStudying.
  ///
  /// In en, this message translates to:
  /// **'Studying'**
  String get premadeHabitStudying;

  /// No description provided for @premadeHabitWork.
  ///
  /// In en, this message translates to:
  /// **'Work'**
  String get premadeHabitWork;

  /// No description provided for @premadeHabitResearch.
  ///
  /// In en, this message translates to:
  /// **'Research'**
  String get premadeHabitResearch;

  /// No description provided for @premadeHabitRead.
  ///
  /// In en, this message translates to:
  /// **'Read'**
  String get premadeHabitRead;

  /// No description provided for @premadeHabitPraying.
  ///
  /// In en, this message translates to:
  /// **'Praying'**
  String get premadeHabitPraying;

  /// No description provided for @premadeHabitProductivitySession.
  ///
  /// In en, this message translates to:
  /// **'Productivity session'**
  String get premadeHabitProductivitySession;

  /// No description provided for @premadeSheetTitle.
  ///
  /// In en, this message translates to:
  /// **'Select Habit'**
  String get premadeSheetTitle;

  /// No description provided for @premadeSheetDescCreate.
  ///
  /// In en, this message translates to:
  /// **'Choose a habit from categories — or skip and create your own habit'**
  String get premadeSheetDescCreate;

  /// No description provided for @premadeSheetDescEdit.
  ///
  /// In en, this message translates to:
  /// **'Notifications, UI styling, and text gets customized based on the chosen habit.'**
  String get premadeSheetDescEdit;

  /// No description provided for @overrideCurrentConfigTitle.
  ///
  /// In en, this message translates to:
  /// **'Override current configuration?'**
  String get overrideCurrentConfigTitle;

  /// No description provided for @overrideCurrentConfigDesc.
  ///
  /// In en, this message translates to:
  /// **'Override current habit details with the template or keep current options?'**
  String get overrideCurrentConfigDesc;

  /// No description provided for @overrideCurrentConfigOverride.
  ///
  /// In en, this message translates to:
  /// **'Override'**
  String get overrideCurrentConfigOverride;

  /// No description provided for @overrideCurrentConfigKeepCurrent.
  ///
  /// In en, this message translates to:
  /// **'Keep current'**
  String get overrideCurrentConfigKeepCurrent;

  /// No description provided for @apply.
  ///
  /// In en, this message translates to:
  /// **'Apply'**
  String get apply;

  /// No description provided for @deleteAccount.
  ///
  /// In en, this message translates to:
  /// **'Delete account'**
  String get deleteAccount;

  /// No description provided for @deleteAccountDesc.
  ///
  /// In en, this message translates to:
  /// **'Deletes your account from our servers. Encrypted backups in your Google Drive\'s habitt_backups folder will remain — delete them manually if needed.'**
  String get deleteAccountDesc;

  /// No description provided for @accountDeletedSuccessfully.
  ///
  /// In en, this message translates to:
  /// **'Account deleted successfully'**
  String get accountDeletedSuccessfully;

  /// No description provided for @accountDeletionFailed.
  ///
  /// In en, this message translates to:
  /// **'Account deletion failed: {errorMessage}'**
  String accountDeletionFailed(Object errorMessage);

  /// No description provided for @backupFound.
  ///
  /// In en, this message translates to:
  /// **'Backup found'**
  String get backupFound;

  /// No description provided for @backupFoundDesc.
  ///
  /// In en, this message translates to:
  /// **'Your Google Drive has a backup. Which data do you want to keep? Syncing won’t start until you choose an option.'**
  String get backupFoundDesc;

  /// No description provided for @merge.
  ///
  /// In en, this message translates to:
  /// **'Merge'**
  String get merge;

  /// No description provided for @overwriteLocalDataTitle.
  ///
  /// In en, this message translates to:
  /// **'Overwrite local data?'**
  String get overwriteLocalDataTitle;

  /// No description provided for @overwriteLocalDataDesc.
  ///
  /// In en, this message translates to:
  /// **'This will permanently replace all your local data with the backup. This action cannot be undone.'**
  String get overwriteLocalDataDesc;

  /// No description provided for @overwrite.
  ///
  /// In en, this message translates to:
  /// **'Overwrite'**
  String get overwrite;

  /// No description provided for @syncSectionTitle.
  ///
  /// In en, this message translates to:
  /// **'Sync'**
  String get syncSectionTitle;

  /// No description provided for @disconnectGoogleDrive.
  ///
  /// In en, this message translates to:
  /// **'Disconnect Google Drive'**
  String get disconnectGoogleDrive;

  /// No description provided for @connectGoogleDrive.
  ///
  /// In en, this message translates to:
  /// **'Connect Google Drive'**
  String get connectGoogleDrive;

  /// No description provided for @pauseHabit.
  ///
  /// In en, this message translates to:
  /// **'Pause Habit'**
  String get pauseHabit;

  /// No description provided for @pauseHabitName.
  ///
  /// In en, this message translates to:
  /// **'Pause \'{name}\''**
  String pauseHabitName(Object name);

  /// No description provided for @unpauseHabit.
  ///
  /// In en, this message translates to:
  /// **'Unpause Habit'**
  String get unpauseHabit;

  /// No description provided for @pauseHabitDesc.
  ///
  /// In en, this message translates to:
  /// **'While paused, this habit won\'t appear in your daily list. Your streak and stats will be preserved.'**
  String get pauseHabitDesc;

  /// No description provided for @habitPaused.
  ///
  /// In en, this message translates to:
  /// **'Habit paused!'**
  String get habitPaused;

  /// No description provided for @habitUnpaused.
  ///
  /// In en, this message translates to:
  /// **'Habit unpaused!'**
  String get habitUnpaused;

  /// No description provided for @localBackups.
  ///
  /// In en, this message translates to:
  /// **'Local Backups'**
  String get localBackups;

  /// No description provided for @localBackupsDesc.
  ///
  /// In en, this message translates to:
  /// **'Export or import encrypted backup files on this device'**
  String get localBackupsDesc;

  /// No description provided for @exportBackup.
  ///
  /// In en, this message translates to:
  /// **'Export Backup'**
  String get exportBackup;

  /// No description provided for @exportBackupDesc.
  ///
  /// In en, this message translates to:
  /// **'Save an encrypted backup file to your device'**
  String get exportBackupDesc;

  /// No description provided for @importBackup.
  ///
  /// In en, this message translates to:
  /// **'Import Backup'**
  String get importBackup;

  /// No description provided for @importBackupDesc.
  ///
  /// In en, this message translates to:
  /// **'Restore from an encrypted backup file'**
  String get importBackupDesc;

  /// No description provided for @exportSuccess.
  ///
  /// In en, this message translates to:
  /// **'Backup exported successfully.'**
  String get exportSuccess;

  /// No description provided for @exportFailed.
  ///
  /// In en, this message translates to:
  /// **'Export failed. Please try again.'**
  String get exportFailed;

  /// No description provided for @importSuccess.
  ///
  /// In en, this message translates to:
  /// **'Backup imported successfully.'**
  String get importSuccess;

  /// No description provided for @importFailed.
  ///
  /// In en, this message translates to:
  /// **'Import failed. Please try again.'**
  String get importFailed;

  /// No description provided for @setPin.
  ///
  /// In en, this message translates to:
  /// **'Set PIN'**
  String get setPin;

  /// No description provided for @pinEnabled.
  ///
  /// In en, this message translates to:
  /// **'PIN enabled'**
  String get pinEnabled;

  /// No description provided for @changePin.
  ///
  /// In en, this message translates to:
  /// **'Change PIN'**
  String get changePin;

  /// No description provided for @removePin.
  ///
  /// In en, this message translates to:
  /// **'Remove PIN'**
  String get removePin;

  /// No description provided for @revealPin.
  ///
  /// In en, this message translates to:
  /// **'Show PIN'**
  String get revealPin;

  /// No description provided for @confirmPin.
  ///
  /// In en, this message translates to:
  /// **'Confirm PIN'**
  String get confirmPin;

  /// No description provided for @currentPin.
  ///
  /// In en, this message translates to:
  /// **'Current PIN'**
  String get currentPin;

  /// No description provided for @newPin.
  ///
  /// In en, this message translates to:
  /// **'New PIN'**
  String get newPin;

  /// No description provided for @confirmNewPin.
  ///
  /// In en, this message translates to:
  /// **'Confirm new PIN'**
  String get confirmNewPin;

  /// No description provided for @pinMismatch.
  ///
  /// In en, this message translates to:
  /// **'PINs don\'t match'**
  String get pinMismatch;

  /// No description provided for @pinChangedSuccess.
  ///
  /// In en, this message translates to:
  /// **'PIN changed'**
  String get pinChangedSuccess;

  /// No description provided for @pinRemovedSuccess.
  ///
  /// In en, this message translates to:
  /// **'PIN removed'**
  String get pinRemovedSuccess;

  /// No description provided for @pinSetSuccess.
  ///
  /// In en, this message translates to:
  /// **'PIN set'**
  String get pinSetSuccess;

  /// No description provided for @pinCopied.
  ///
  /// In en, this message translates to:
  /// **'PIN copied'**
  String get pinCopied;

  /// No description provided for @exportUnencryptedWarningTitle.
  ///
  /// In en, this message translates to:
  /// **'Export without encryption?'**
  String get exportUnencryptedWarningTitle;

  /// No description provided for @exportUnencryptedWarningDesc.
  ///
  /// In en, this message translates to:
  /// **'No PIN is set. This backup file will not be encrypted. Anyone with access to the file will be able to read your data.'**
  String get exportUnencryptedWarningDesc;

  /// No description provided for @exportUnencryptedConfirm.
  ///
  /// In en, this message translates to:
  /// **'Export anyway'**
  String get exportUnencryptedConfirm;

  /// No description provided for @enterPinToDecrypt.
  ///
  /// In en, this message translates to:
  /// **'Enter the backup PIN'**
  String get enterPinToDecrypt;

  /// No description provided for @wrongPin.
  ///
  /// In en, this message translates to:
  /// **'Wrong PIN. Please try again.'**
  String get wrongPin;

  /// No description provided for @importSuccessPinSaved.
  ///
  /// In en, this message translates to:
  /// **'Backup imported. PIN saved for future backups.'**
  String get importSuccessPinSaved;

  /// No description provided for @useThisPinQuestion.
  ///
  /// In en, this message translates to:
  /// **'Use this PIN for future backups?'**
  String get useThisPinQuestion;

  /// No description provided for @savePin.
  ///
  /// In en, this message translates to:
  /// **'Save PIN'**
  String get savePin;

  /// No description provided for @removePinDesc.
  ///
  /// In en, this message translates to:
  /// **'Future backup files will not be encrypted. Anyone with access to the file will be able to read your data.'**
  String get removePinDesc;

  /// No description provided for @connectICloud.
  ///
  /// In en, this message translates to:
  /// **'Connect iCloud'**
  String get connectICloud;

  /// No description provided for @disconnectICloud.
  ///
  /// In en, this message translates to:
  /// **'Disconnect iCloud'**
  String get disconnectICloud;

  /// No description provided for @syncFailedDrive.
  ///
  /// In en, this message translates to:
  /// **'Google Drive sync failed'**
  String get syncFailedDrive;

  /// No description provided for @syncFailedICloud.
  ///
  /// In en, this message translates to:
  /// **'iCloud unavailable — check Settings'**
  String get syncFailedICloud;

  /// No description provided for @syncFailedICloudQuota.
  ///
  /// In en, this message translates to:
  /// **'Not enough iCloud storage'**
  String get syncFailedICloudQuota;

  /// No description provided for @syncWarningICloudQuota.
  ///
  /// In en, this message translates to:
  /// **'Apple storage full — data saved locally only'**
  String get syncWarningICloudQuota;

  /// No description provided for @syncFailedDriveQuota.
  ///
  /// In en, this message translates to:
  /// **'Google Drive storage full'**
  String get syncFailedDriveQuota;

  /// No description provided for @singular.
  ///
  /// In en, this message translates to:
  /// **'Singular'**
  String get singular;

  /// No description provided for @singularHint.
  ///
  /// In en, this message translates to:
  /// **'e.g. glass'**
  String get singularHint;

  /// No description provided for @plural.
  ///
  /// In en, this message translates to:
  /// **'Plural'**
  String get plural;

  /// No description provided for @pluralHint.
  ///
  /// In en, this message translates to:
  /// **'e.g. glasses'**
  String get pluralHint;

  /// No description provided for @habitNames.
  ///
  /// In en, this message translates to:
  /// **'Habit names'**
  String get habitNames;

  /// No description provided for @habitNamesDesc.
  ///
  /// In en, this message translates to:
  /// **'Set a custom habit name for each language. When you switch the app language, the matching name will be shown automatically.'**
  String get habitNamesDesc;

  /// No description provided for @autoAssignHabitNames.
  ///
  /// In en, this message translates to:
  /// **'Auto-assign habit names'**
  String get autoAssignHabitNames;

  /// No description provided for @autoAssignHabitNamesDesc.
  ///
  /// In en, this message translates to:
  /// **'Automatically saves your habit name for the current language each time you save.'**
  String get autoAssignHabitNamesDesc;

  /// No description provided for @holdToCompleteTipTitle.
  ///
  /// In en, this message translates to:
  /// **'Hold to complete'**
  String get holdToCompleteTipTitle;

  /// No description provided for @holdToCompleteTipBody.
  ///
  /// In en, this message translates to:
  /// **'Hold the checkmark to instantly log your full target.'**
  String get holdToCompleteTipBody;

  /// No description provided for @syncOverlayTitleSyncing.
  ///
  /// In en, this message translates to:
  /// **'Syncing'**
  String get syncOverlayTitleSyncing;

  /// No description provided for @syncOverlayTitleUploading.
  ///
  /// In en, this message translates to:
  /// **'Uploading'**
  String get syncOverlayTitleUploading;

  /// No description provided for @syncOverlayTitleUpToDate.
  ///
  /// In en, this message translates to:
  /// **'Up to date'**
  String get syncOverlayTitleUpToDate;

  /// No description provided for @syncOverlayUpdatesRemaining.
  ///
  /// In en, this message translates to:
  /// **'{count} updates remaining...'**
  String syncOverlayUpdatesRemaining(int count);

  /// No description provided for @syncOverlayDownloadingBackup.
  ///
  /// In en, this message translates to:
  /// **'Downloading backup...'**
  String get syncOverlayDownloadingBackup;

  /// No description provided for @syncOverlayUploadingChanges.
  ///
  /// In en, this message translates to:
  /// **'Uploading recent changes to cloud...'**
  String get syncOverlayUploadingChanges;

  /// No description provided for @showUploadActivity.
  ///
  /// In en, this message translates to:
  /// **'Show upload activity'**
  String get showUploadActivity;

  /// No description provided for @showUploadActivityDesc.
  ///
  /// In en, this message translates to:
  /// **'When on, a sync overlay appears while changes are being uploaded to the cloud. Turn off to upload silently in the background.'**
  String get showUploadActivityDesc;

  /// No description provided for @syncOverlayTitleOptimizing.
  ///
  /// In en, this message translates to:
  /// **'Optimizing'**
  String get syncOverlayTitleOptimizing;

  /// No description provided for @syncOverlayOptimizingRemaining.
  ///
  /// In en, this message translates to:
  /// **'{count} files remaining...'**
  String syncOverlayOptimizingRemaining(int count);

  /// No description provided for @followHabitSchedule.
  ///
  /// In en, this message translates to:
  /// **'Follow habit schedule'**
  String get followHabitSchedule;

  /// No description provided for @notificationScheduleDependencyTip.
  ///
  /// In en, this message translates to:
  /// **'This reminder only fires on days the habit is scheduled to appear.'**
  String get notificationScheduleDependencyTip;

  /// No description provided for @notificationWeekdaysFixedTip.
  ///
  /// In en, this message translates to:
  /// **'Habit will never appear on disabled days, to change this edit your weekly scheduling options.'**
  String get notificationWeekdaysFixedTip;

  /// No description provided for @importHabitKitDesc.
  ///
  /// In en, this message translates to:
  /// **'Your habits and history will be imported.'**
  String get importHabitKitDesc;

  /// No description provided for @importHabitKitMergeDesc.
  ///
  /// In en, this message translates to:
  /// **'Keep your habits and add {appName}\'s. Habits with the same name combine.'**
  String importHabitKitMergeDesc(String appName);

  /// No description provided for @importHabitKitReplaceDesc.
  ///
  /// In en, this message translates to:
  /// **'Deletes your current habits first, then imports from {appName}. This can\'t be undone.'**
  String importHabitKitReplaceDesc(Object appName);

  /// No description provided for @importHabitKitNote.
  ///
  /// In en, this message translates to:
  /// **'Icons & colors may change, “bad habits” are imported as regular habits'**
  String get importHabitKitNote;

  /// No description provided for @replace.
  ///
  /// In en, this message translates to:
  /// **'Replace'**
  String get replace;

  /// No description provided for @importFromOtherApps.
  ///
  /// In en, this message translates to:
  /// **'Import from other apps'**
  String get importFromOtherApps;

  /// No description provided for @importHabitKitTitle.
  ///
  /// In en, this message translates to:
  /// **'Import {appName} data'**
  String importHabitKitTitle(String appName);

  /// No description provided for @backupBeforeImporting.
  ///
  /// In en, this message translates to:
  /// **'It\'s strongly recommended to back up your data before proceeding.'**
  String get backupBeforeImporting;

  /// No description provided for @streakCelebration.
  ///
  /// In en, this message translates to:
  /// **'Streak celebration'**
  String get streakCelebration;

  /// No description provided for @streakCelebrationDesc.
  ///
  /// In en, this message translates to:
  /// **'Show a celebration when your perfect-days streak grows.'**
  String get streakCelebrationDesc;

  /// No description provided for @completionSound.
  ///
  /// In en, this message translates to:
  /// **'Completion sound'**
  String get completionSound;

  /// No description provided for @completionSoundDesc.
  ///
  /// In en, this message translates to:
  /// **'Play a short sound when you complete a habit.'**
  String get completionSoundDesc;

  /// No description provided for @greatProgress.
  ///
  /// In en, this message translates to:
  /// **'Great progress'**
  String get greatProgress;

  /// No description provided for @buildingRealConsistency.
  ///
  /// In en, this message translates to:
  /// **'You\'re building real consistency'**
  String get buildingRealConsistency;

  /// No description provided for @keepGoing.
  ///
  /// In en, this message translates to:
  /// **'Keep going!'**
  String get keepGoing;

  /// No description provided for @goodJob.
  ///
  /// In en, this message translates to:
  /// **'Good job!'**
  String get goodJob;

  /// No description provided for @bravo.
  ///
  /// In en, this message translates to:
  /// **'Bravo!'**
  String get bravo;

  /// No description provided for @keepItUp.
  ///
  /// In en, this message translates to:
  /// **'Keep it up!'**
  String get keepItUp;

  /// No description provided for @youreALegend.
  ///
  /// In en, this message translates to:
  /// **'You\'re a legend!'**
  String get youreALegend;

  /// No description provided for @streakInventYou.
  ///
  /// In en, this message translates to:
  /// **'If you didn\'t exist, we\'d have to invent you!'**
  String get streakInventYou;

  /// No description provided for @streakPraiseExtra1.
  ///
  /// In en, this message translates to:
  /// **'That\'s the way, champ!'**
  String get streakPraiseExtra1;

  /// No description provided for @streakPraiseExtra2.
  ///
  /// In en, this message translates to:
  /// **'Well done, you!'**
  String get streakPraiseExtra2;

  /// No description provided for @streakPraiseExtra3.
  ///
  /// In en, this message translates to:
  /// **'Hats off to you!'**
  String get streakPraiseExtra3;

  /// No description provided for @backAtIt.
  ///
  /// In en, this message translates to:
  /// **'Back at it'**
  String get backAtIt;

  /// No description provided for @timeForHabits.
  ///
  /// In en, this message translates to:
  /// **'Time for habits?'**
  String get timeForHabits;

  /// No description provided for @notificationDismissAction.
  ///
  /// In en, this message translates to:
  /// **'Dismiss'**
  String get notificationDismissAction;

  /// No description provided for @notificationCompleteAction.
  ///
  /// In en, this message translates to:
  /// **'Complete'**
  String get notificationCompleteAction;

  /// No description provided for @notificationSoundSettingTitle.
  ///
  /// In en, this message translates to:
  /// **'Notification sound'**
  String get notificationSoundSettingTitle;

  /// No description provided for @notificationSoundSettingSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Sound played for reminders'**
  String get notificationSoundSettingSubtitle;

  /// No description provided for @habitSoundTitle.
  ///
  /// In en, this message translates to:
  /// **'Reminder sound'**
  String get habitSoundTitle;

  /// No description provided for @habitAlarmTitle.
  ///
  /// In en, this message translates to:
  /// **'Alarm'**
  String get habitAlarmTitle;

  /// No description provided for @habitAlarmSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Keeps ringing until you dismiss it. Best for urgent habits like medicine.'**
  String get habitAlarmSubtitle;

  /// No description provided for @useGlobalDefaultSound.
  ///
  /// In en, this message translates to:
  /// **'Use global default'**
  String get useGlobalDefaultSound;

  /// No description provided for @soundNumbered.
  ///
  /// In en, this message translates to:
  /// **'Sound {number}'**
  String soundNumbered(int number);

  /// No description provided for @notificationSoundAppDefault.
  ///
  /// In en, this message translates to:
  /// **'App Default'**
  String get notificationSoundAppDefault;

  /// No description provided for @notificationSoundSystemDefault.
  ///
  /// In en, this message translates to:
  /// **'System Default'**
  String get notificationSoundSystemDefault;

  /// No description provided for @optional.
  ///
  /// In en, this message translates to:
  /// **'Optional'**
  String get optional;

  /// No description provided for @buyMeACoffee.
  ///
  /// In en, this message translates to:
  /// **'Buy me a coffee'**
  String get buyMeACoffee;

  /// No description provided for @makeOneTimeDonationOfAnyAmount.
  ///
  /// In en, this message translates to:
  /// **'Make a one-time donation of any amount'**
  String get makeOneTimeDonationOfAnyAmount;

  /// No description provided for @donate.
  ///
  /// In en, this message translates to:
  /// **'Donate'**
  String get donate;

  /// No description provided for @everyDonationHelpsSupportFutureUpdates.
  ///
  /// In en, this message translates to:
  /// **'Every donation helps support future updates'**
  String get everyDonationHelpsSupportFutureUpdates;

  /// No description provided for @today.
  ///
  /// In en, this message translates to:
  /// **'Today'**
  String get today;

  /// No description provided for @showCategoriesOnMainPage.
  ///
  /// In en, this message translates to:
  /// **'Habit categories'**
  String get showCategoriesOnMainPage;

  /// No description provided for @showCategoriesOnMainPageDesc.
  ///
  /// In en, this message translates to:
  /// **'A category filter will appear above your habits on the home screen.'**
  String get showCategoriesOnMainPageDesc;

  /// No description provided for @outdatedDeviceTitle.
  ///
  /// In en, this message translates to:
  /// **'Update your other device'**
  String get outdatedDeviceTitle;

  /// No description provided for @outdatedDeviceMessage.
  ///
  /// In en, this message translates to:
  /// **'Another devices on your account is running an outdated version of Habitt. Please update it to the latest version to ensure proper syncing.'**
  String get outdatedDeviceMessage;

  /// No description provided for @gotIt.
  ///
  /// In en, this message translates to:
  /// **'Got it'**
  String get gotIt;

  /// No description provided for @timerDialogTitle.
  ///
  /// In en, this message translates to:
  /// **'Start a timer'**
  String get timerDialogTitle;

  /// No description provided for @timerCloseHint.
  ///
  /// In en, this message translates to:
  /// **'You can close this screen. The timer will keep running'**
  String get timerCloseHint;

  /// No description provided for @timerInProgress.
  ///
  /// In en, this message translates to:
  /// **'In progress...'**
  String get timerInProgress;

  /// No description provided for @timerPaused.
  ///
  /// In en, this message translates to:
  /// **'Paused'**
  String get timerPaused;

  /// No description provided for @completeHabit.
  ///
  /// In en, this message translates to:
  /// **'Complete habit'**
  String get completeHabit;

  /// No description provided for @timerPauseToEditHint.
  ///
  /// In en, this message translates to:
  /// **'Pause the timer to edit progress manually'**
  String get timerPauseToEditHint;

  /// No description provided for @timerAlreadyRunningTitle.
  ///
  /// In en, this message translates to:
  /// **'A timer is already running'**
  String get timerAlreadyRunningTitle;

  /// No description provided for @timerSwitchDesc.
  ///
  /// In en, this message translates to:
  /// **'Stop the current timer and start one for \"{name}\" instead?'**
  String timerSwitchDesc(String name);

  /// No description provided for @timerStopAndStart.
  ///
  /// In en, this message translates to:
  /// **'Stop & start'**
  String get timerStopAndStart;

  /// No description provided for @habitPausedDesc.
  ///
  /// In en, this message translates to:
  /// **'This habit is currently paused. To add any progress you must unpause it first.'**
  String get habitPausedDesc;

  /// No description provided for @habitDeletedDesc.
  ///
  /// In en, this message translates to:
  /// **'This habit has been deleted. To add any progress you must restore it first.'**
  String get habitDeletedDesc;

  /// No description provided for @deleted.
  ///
  /// In en, this message translates to:
  /// **'Deleted'**
  String get deleted;

  /// No description provided for @noDeletedHabits.
  ///
  /// In en, this message translates to:
  /// **'No deleted habits'**
  String get noDeletedHabits;

  /// No description provided for @deletedHabits.
  ///
  /// In en, this message translates to:
  /// **'Deleted habits'**
  String get deletedHabits;

  /// No description provided for @unpause.
  ///
  /// In en, this message translates to:
  /// **'Unpause'**
  String get unpause;

  /// No description provided for @habitRestored.
  ///
  /// In en, this message translates to:
  /// **'Habit restored!'**
  String get habitRestored;

  /// No description provided for @later.
  ///
  /// In en, this message translates to:
  /// **'Later'**
  String get later;

  /// No description provided for @consistencyMessage.
  ///
  /// In en, this message translates to:
  /// **'You have been lacking consistency in recent sessions. Get back on track!'**
  String get consistencyMessage;

  /// No description provided for @current.
  ///
  /// In en, this message translates to:
  /// **'Current'**
  String get current;

  /// No description provided for @suggested.
  ///
  /// In en, this message translates to:
  /// **'Suggested'**
  String get suggested;

  /// No description provided for @needed.
  ///
  /// In en, this message translates to:
  /// **'Needed'**
  String get needed;

  /// No description provided for @streakFadingNudge1.
  ///
  /// In en, this message translates to:
  /// **'Don\'t let yourself down'**
  String get streakFadingNudge1;

  /// No description provided for @streakFadingNudge2.
  ///
  /// In en, this message translates to:
  /// **'Your streak is slipping'**
  String get streakFadingNudge2;

  /// No description provided for @streakFadingNudge3.
  ///
  /// In en, this message translates to:
  /// **'Time to get back on track'**
  String get streakFadingNudge3;

  /// No description provided for @streakFadingPartial1.
  ///
  /// In en, this message translates to:
  /// **'Good start, now finish it'**
  String get streakFadingPartial1;

  /// No description provided for @streakFadingPartial2.
  ///
  /// In en, this message translates to:
  /// **'Almost there, finish it off'**
  String get streakFadingPartial2;

  /// No description provided for @streakCriticalWarning1.
  ///
  /// In en, this message translates to:
  /// **'Last chance to save your streak!'**
  String get streakCriticalWarning1;

  /// No description provided for @streakCriticalWarning2.
  ///
  /// In en, this message translates to:
  /// **'Don\'t miss today!'**
  String get streakCriticalWarning2;

  /// No description provided for @streakCriticalPartial1.
  ///
  /// In en, this message translates to:
  /// **'Finish today to increase your streak'**
  String get streakCriticalPartial1;

  /// No description provided for @streakCriticalPartial2.
  ///
  /// In en, this message translates to:
  /// **'So close, finish and it grows'**
  String get streakCriticalPartial2;

  /// No description provided for @deletedToday.
  ///
  /// In en, this message translates to:
  /// **'Today'**
  String get deletedToday;

  /// No description provided for @deletedOneDayAgo.
  ///
  /// In en, this message translates to:
  /// **'1 day ago'**
  String get deletedOneDayAgo;

  /// No description provided for @deletedDaysAgoLabel.
  ///
  /// In en, this message translates to:
  /// **'{days} days ago'**
  String deletedDaysAgoLabel(Object days);

  /// No description provided for @deletedHabitsPageDesc.
  ///
  /// In en, this message translates to:
  /// **'Deleted habits stay here for 30 days, then they\'re permanently removed.'**
  String get deletedHabitsPageDesc;

  /// No description provided for @restoreDeletedHabitConfirm.
  ///
  /// In en, this message translates to:
  /// **'Restore this habit? Its streak will reflect any days it missed while deleted.'**
  String get restoreDeletedHabitConfirm;

  /// No description provided for @healthSyncSectionTitleApple.
  ///
  /// In en, this message translates to:
  /// **'Sync with Apple Health'**
  String get healthSyncSectionTitleApple;

  /// No description provided for @healthSyncSectionTitleAndroid.
  ///
  /// In en, this message translates to:
  /// **'Sync with Health Connect'**
  String get healthSyncSectionTitleAndroid;

  /// No description provided for @healthSyncSectionDescApple.
  ///
  /// In en, this message translates to:
  /// **'Update this habit\'s progress automatically from Apple Health'**
  String get healthSyncSectionDescApple;

  /// No description provided for @healthSyncSectionDescAndroid.
  ///
  /// In en, this message translates to:
  /// **'Update this habit\'s progress automatically from Health Connect'**
  String get healthSyncSectionDescAndroid;

  /// No description provided for @healthMetricSteps.
  ///
  /// In en, this message translates to:
  /// **'Steps'**
  String get healthMetricSteps;

  /// No description provided for @healthMetricSleep.
  ///
  /// In en, this message translates to:
  /// **'Sleep'**
  String get healthMetricSleep;

  /// No description provided for @healthMetricExerciseMinutes.
  ///
  /// In en, this message translates to:
  /// **'Workout'**
  String get healthMetricExerciseMinutes;

  /// No description provided for @healthMetricMindfulMinutes.
  ///
  /// In en, this message translates to:
  /// **'Mindfulness'**
  String get healthMetricMindfulMinutes;

  /// No description provided for @healthMetricActivity.
  ///
  /// In en, this message translates to:
  /// **'Activity'**
  String get healthMetricActivity;

  /// No description provided for @healthMetricActiveCalories.
  ///
  /// In en, this message translates to:
  /// **'Active calories'**
  String get healthMetricActiveCalories;

  /// No description provided for @healthMetricTotalCalories.
  ///
  /// In en, this message translates to:
  /// **'Total calories'**
  String get healthMetricTotalCalories;

  /// No description provided for @healthPermissionDeniedMessage.
  ///
  /// In en, this message translates to:
  /// **'Habitt doesn\'t have permission to read this data. You can enable access in Settings.'**
  String get healthPermissionDeniedMessage;

  /// No description provided for @calorie.
  ///
  /// In en, this message translates to:
  /// **'calorie'**
  String get calorie;

  /// No description provided for @calories.
  ///
  /// In en, this message translates to:
  /// **'calories'**
  String get calories;

  /// No description provided for @premadeSectionWorkouts.
  ///
  /// In en, this message translates to:
  /// **'Workouts'**
  String get premadeSectionWorkouts;

  /// No description provided for @premadeHabitWorkoutWalking.
  ///
  /// In en, this message translates to:
  /// **'Walking'**
  String get premadeHabitWorkoutWalking;

  /// No description provided for @premadeHabitWorkoutRunning.
  ///
  /// In en, this message translates to:
  /// **'Running'**
  String get premadeHabitWorkoutRunning;

  /// No description provided for @premadeHabitWorkoutCycling.
  ///
  /// In en, this message translates to:
  /// **'Cycling'**
  String get premadeHabitWorkoutCycling;

  /// No description provided for @premadeHabitWorkoutSwimming.
  ///
  /// In en, this message translates to:
  /// **'Swimming'**
  String get premadeHabitWorkoutSwimming;

  /// No description provided for @premadeHabitWorkoutHiking.
  ///
  /// In en, this message translates to:
  /// **'Hiking'**
  String get premadeHabitWorkoutHiking;

  /// No description provided for @premadeHabitWorkoutFlexibility.
  ///
  /// In en, this message translates to:
  /// **'Stretching'**
  String get premadeHabitWorkoutFlexibility;

  /// No description provided for @premadeHabitWorkoutDancing.
  ///
  /// In en, this message translates to:
  /// **'Dancing'**
  String get premadeHabitWorkoutDancing;

  /// No description provided for @premadeHabitWorkoutRowing.
  ///
  /// In en, this message translates to:
  /// **'Rowing'**
  String get premadeHabitWorkoutRowing;

  /// No description provided for @premadeHabitWorkoutCombined.
  ///
  /// In en, this message translates to:
  /// **'Workout'**
  String get premadeHabitWorkoutCombined;

  /// No description provided for @healthConnectedStatusApple.
  ///
  /// In en, this message translates to:
  /// **'Connected to Apple Health'**
  String get healthConnectedStatusApple;

  /// No description provided for @healthConnectedStatusAndroid.
  ///
  /// In en, this message translates to:
  /// **'Connected to Health Connect'**
  String get healthConnectedStatusAndroid;

  /// No description provided for @healthTrackByDuration.
  ///
  /// In en, this message translates to:
  /// **'Duration'**
  String get healthTrackByDuration;

  /// No description provided for @healthTrackByCount.
  ///
  /// In en, this message translates to:
  /// **'Count'**
  String get healthTrackByCount;

  /// No description provided for @healthTargetBedtime.
  ///
  /// In en, this message translates to:
  /// **'Target bedtime'**
  String get healthTargetBedtime;

  /// No description provided for @healthTargetWakeTime.
  ///
  /// In en, this message translates to:
  /// **'Target wake time'**
  String get healthTargetWakeTime;

  /// No description provided for @healthToleranceLoose.
  ///
  /// In en, this message translates to:
  /// **'Loose'**
  String get healthToleranceLoose;

  /// No description provided for @healthToleranceRegular.
  ///
  /// In en, this message translates to:
  /// **'Regular'**
  String get healthToleranceRegular;

  /// No description provided for @healthToleranceStrict.
  ///
  /// In en, this message translates to:
  /// **'Strict'**
  String get healthToleranceStrict;

  /// No description provided for @healthLastNight.
  ///
  /// In en, this message translates to:
  /// **'Last night'**
  String get healthLastNight;

  /// No description provided for @healthMetricPickerTitle.
  ///
  /// In en, this message translates to:
  /// **'What to sync?'**
  String get healthMetricPickerTitle;

  /// No description provided for @premadeRequestHabitPrompt.
  ///
  /// In en, this message translates to:
  /// **'Don\'t see your habit?'**
  String get premadeRequestHabitPrompt;

  /// No description provided for @premadeRequestHabitLink.
  ///
  /// In en, this message translates to:
  /// **'Suggest one'**
  String get premadeRequestHabitLink;

  /// No description provided for @habitRequestEmailSubject.
  ///
  /// In en, this message translates to:
  /// **'Habit Request'**
  String get habitRequestEmailSubject;

  /// No description provided for @healthToleranceMinutesValue.
  ///
  /// In en, this message translates to:
  /// **'{minutes} minutes'**
  String healthToleranceMinutesValue(Object minutes);

  /// No description provided for @healthToleranceHourValue.
  ///
  /// In en, this message translates to:
  /// **'1 hour'**
  String get healthToleranceHourValue;

  /// No description provided for @healthToleranceDescBedtime.
  ///
  /// In en, this message translates to:
  /// **'Going to bed earlier than your target is always fine. You can also go up to {duration} late and it still counts'**
  String healthToleranceDescBedtime(Object duration);

  /// No description provided for @healthToleranceDescWakeTime.
  ///
  /// In en, this message translates to:
  /// **'Waking up earlier than your target is always fine. You can also wake up to {duration} late and it still counts'**
  String healthToleranceDescWakeTime(Object duration);

  /// No description provided for @healthToleranceDescSleep.
  ///
  /// In en, this message translates to:
  /// **'Sleeping more than your target is always fine. You can also sleep up to {duration} less and it still counts'**
  String healthToleranceDescSleep(Object duration);

  /// No description provided for @healthMetricDescSteps.
  ///
  /// In en, this message translates to:
  /// **'Tracks your steps'**
  String get healthMetricDescSteps;

  /// No description provided for @healthMetricDescSleep.
  ///
  /// In en, this message translates to:
  /// **'Tracks your sleep time'**
  String get healthMetricDescSleep;

  /// No description provided for @healthMetricDescWorkouts.
  ///
  /// In en, this message translates to:
  /// **'Tracks all your workouts'**
  String get healthMetricDescWorkouts;

  /// No description provided for @healthMetricDescMindfulness.
  ///
  /// In en, this message translates to:
  /// **'Tracks your mindfulness sessions'**
  String get healthMetricDescMindfulness;

  /// No description provided for @healthMetricDescActivity.
  ///
  /// In en, this message translates to:
  /// **'Tracks your exercise ring from Apple Watch'**
  String get healthMetricDescActivity;

  /// No description provided for @healthMetricDescActiveCalories.
  ///
  /// In en, this message translates to:
  /// **'Tracks your active calories burned'**
  String get healthMetricDescActiveCalories;

  /// No description provided for @healthMetricDescTotalCalories.
  ///
  /// In en, this message translates to:
  /// **'Tracks your total calories burned'**
  String get healthMetricDescTotalCalories;

  /// No description provided for @healthMetricDescBedtime.
  ///
  /// In en, this message translates to:
  /// **'Tracks when you went to sleep'**
  String get healthMetricDescBedtime;

  /// No description provided for @healthMetricDescWakeTime.
  ///
  /// In en, this message translates to:
  /// **'Tracks when you woke up'**
  String get healthMetricDescWakeTime;

  /// No description provided for @premadeHabitMindfulness.
  ///
  /// In en, this message translates to:
  /// **'Mindfulness'**
  String get premadeHabitMindfulness;

  /// No description provided for @premadeHabitActivity.
  ///
  /// In en, this message translates to:
  /// **'Activity'**
  String get premadeHabitActivity;

  /// No description provided for @premadeHabitSleepTime.
  ///
  /// In en, this message translates to:
  /// **'Sleep time'**
  String get premadeHabitSleepTime;

  /// No description provided for @premadeHabitActiveCalories.
  ///
  /// In en, this message translates to:
  /// **'Active calories'**
  String get premadeHabitActiveCalories;

  /// No description provided for @premadeHabitTotalCalories.
  ///
  /// In en, this message translates to:
  /// **'Total calories'**
  String get premadeHabitTotalCalories;

  /// No description provided for @healthWorkoutTypePickerTitle.
  ///
  /// In en, this message translates to:
  /// **'Choose a workout type'**
  String get healthWorkoutTypePickerTitle;

  /// No description provided for @healthWorkoutFilterAny.
  ///
  /// In en, this message translates to:
  /// **'Any'**
  String get healthWorkoutFilterAny;

  /// No description provided for @healthWorkoutLabelAnySingular.
  ///
  /// In en, this message translates to:
  /// **'workout'**
  String get healthWorkoutLabelAnySingular;

  /// No description provided for @healthWorkoutLabelAnyPlural.
  ///
  /// In en, this message translates to:
  /// **'workouts'**
  String get healthWorkoutLabelAnyPlural;

  /// No description provided for @healthWorkoutLabelOtherSingular.
  ///
  /// In en, this message translates to:
  /// **'workout'**
  String get healthWorkoutLabelOtherSingular;

  /// No description provided for @healthWorkoutLabelOtherPlural.
  ///
  /// In en, this message translates to:
  /// **'workouts'**
  String get healthWorkoutLabelOtherPlural;

  /// No description provided for @healthWorkoutLabelWalkingSingular.
  ///
  /// In en, this message translates to:
  /// **'walk'**
  String get healthWorkoutLabelWalkingSingular;

  /// No description provided for @healthWorkoutLabelWalkingPlural.
  ///
  /// In en, this message translates to:
  /// **'walks'**
  String get healthWorkoutLabelWalkingPlural;

  /// No description provided for @healthWorkoutLabelRunningSingular.
  ///
  /// In en, this message translates to:
  /// **'run'**
  String get healthWorkoutLabelRunningSingular;

  /// No description provided for @healthWorkoutLabelRunningPlural.
  ///
  /// In en, this message translates to:
  /// **'runs'**
  String get healthWorkoutLabelRunningPlural;

  /// No description provided for @healthWorkoutLabelCyclingSingular.
  ///
  /// In en, this message translates to:
  /// **'ride'**
  String get healthWorkoutLabelCyclingSingular;

  /// No description provided for @healthWorkoutLabelCyclingPlural.
  ///
  /// In en, this message translates to:
  /// **'rides'**
  String get healthWorkoutLabelCyclingPlural;

  /// No description provided for @healthWorkoutLabelSwimmingSingular.
  ///
  /// In en, this message translates to:
  /// **'swim'**
  String get healthWorkoutLabelSwimmingSingular;

  /// No description provided for @healthWorkoutLabelSwimmingPlural.
  ///
  /// In en, this message translates to:
  /// **'swims'**
  String get healthWorkoutLabelSwimmingPlural;

  /// No description provided for @healthWorkoutLabelHikingSingular.
  ///
  /// In en, this message translates to:
  /// **'hike'**
  String get healthWorkoutLabelHikingSingular;

  /// No description provided for @healthWorkoutLabelHikingPlural.
  ///
  /// In en, this message translates to:
  /// **'hikes'**
  String get healthWorkoutLabelHikingPlural;

  /// No description provided for @healthWorkoutLabelFlexibilitySingular.
  ///
  /// In en, this message translates to:
  /// **'session'**
  String get healthWorkoutLabelFlexibilitySingular;

  /// No description provided for @healthWorkoutLabelFlexibilityPlural.
  ///
  /// In en, this message translates to:
  /// **'sessions'**
  String get healthWorkoutLabelFlexibilityPlural;

  /// No description provided for @healthWorkoutLabelDancingSingular.
  ///
  /// In en, this message translates to:
  /// **'dance'**
  String get healthWorkoutLabelDancingSingular;

  /// No description provided for @healthWorkoutLabelDancingPlural.
  ///
  /// In en, this message translates to:
  /// **'dances'**
  String get healthWorkoutLabelDancingPlural;

  /// No description provided for @healthWorkoutLabelRowingSingular.
  ///
  /// In en, this message translates to:
  /// **'row'**
  String get healthWorkoutLabelRowingSingular;

  /// No description provided for @healthWorkoutLabelRowingPlural.
  ///
  /// In en, this message translates to:
  /// **'rows'**
  String get healthWorkoutLabelRowingPlural;

  /// No description provided for @healthMindfulnessLabelSingular.
  ///
  /// In en, this message translates to:
  /// **'session'**
  String get healthMindfulnessLabelSingular;

  /// No description provided for @healthMindfulnessLabelPlural.
  ///
  /// In en, this message translates to:
  /// **'sessions'**
  String get healthMindfulnessLabelPlural;

  /// No description provided for @overrideFieldsDialogTitle.
  ///
  /// In en, this message translates to:
  /// **'Choose what to update'**
  String get overrideFieldsDialogTitle;

  /// No description provided for @overrideFieldsDialogDesc.
  ///
  /// In en, this message translates to:
  /// **'Pick which parts of your habit should update to match this template. Anything left unchecked keeps its current value.'**
  String get overrideFieldsDialogDesc;

  /// No description provided for @overrideFieldsSelectAll.
  ///
  /// In en, this message translates to:
  /// **'Select all'**
  String get overrideFieldsSelectAll;

  /// No description provided for @overrideFieldsDeselectAll.
  ///
  /// In en, this message translates to:
  /// **'Deselect all'**
  String get overrideFieldsDeselectAll;

  /// No description provided for @overrideFieldName.
  ///
  /// In en, this message translates to:
  /// **'Name'**
  String get overrideFieldName;

  /// No description provided for @overrideFieldIcon.
  ///
  /// In en, this message translates to:
  /// **'Icon'**
  String get overrideFieldIcon;

  /// No description provided for @overrideFieldCategory.
  ///
  /// In en, this message translates to:
  /// **'Category'**
  String get overrideFieldCategory;

  /// No description provided for @overrideFieldTarget.
  ///
  /// In en, this message translates to:
  /// **'Target'**
  String get overrideFieldTarget;

  /// No description provided for @overrideFieldHealthSync.
  ///
  /// In en, this message translates to:
  /// **'Health sync'**
  String get overrideFieldHealthSync;

  /// No description provided for @overrideFieldSchedule.
  ///
  /// In en, this message translates to:
  /// **'Schedule'**
  String get overrideFieldSchedule;

  /// No description provided for @overrideFieldNotifications.
  ///
  /// In en, this message translates to:
  /// **'Notifications'**
  String get overrideFieldNotifications;

  /// No description provided for @timerCompletedNotificationTitle.
  ///
  /// In en, this message translates to:
  /// **'Target reached'**
  String get timerCompletedNotificationTitle;

  /// No description provided for @timerCompletedNotificationBody.
  ///
  /// In en, this message translates to:
  /// **'\'{name}\' reached its target.'**
  String timerCompletedNotificationBody(String name);

  /// No description provided for @healthBedtimeDayTitle.
  ///
  /// In en, this message translates to:
  /// **'Count bedtime on'**
  String get healthBedtimeDayTitle;

  /// No description provided for @healthBedtimeDayWake.
  ///
  /// In en, this message translates to:
  /// **'Wake-up day'**
  String get healthBedtimeDayWake;

  /// No description provided for @healthBedtimeDayBefore.
  ///
  /// In en, this message translates to:
  /// **'Day before'**
  String get healthBedtimeDayBefore;

  /// No description provided for @healthBedtimeDayWakeDesc.
  ///
  /// In en, this message translates to:
  /// **'Your bedtime counts on the day you wake up. Going to bed on Monday night counts for Tuesday'**
  String get healthBedtimeDayWakeDesc;

  /// No description provided for @healthBedtimeDayBeforeDesc.
  ///
  /// In en, this message translates to:
  /// **'Your bedtime counts on the day before you wake up. Going to bed on Monday night counts for Monday'**
  String get healthBedtimeDayBeforeDesc;

  /// No description provided for @healthCardNotSyncedYet.
  ///
  /// In en, this message translates to:
  /// **'Not synced yet'**
  String get healthCardNotSyncedYet;

  /// No description provided for @healthCardSyncing.
  ///
  /// In en, this message translates to:
  /// **'Syncing…'**
  String get healthCardSyncing;

  /// No description provided for @healthCardPermissionNeeded.
  ///
  /// In en, this message translates to:
  /// **'Allow access to keep syncing'**
  String get healthCardPermissionNeeded;

  /// No description provided for @healthCardLast7Days.
  ///
  /// In en, this message translates to:
  /// **'Last 7 days'**
  String get healthCardLast7Days;

  /// No description provided for @healthCardNoData.
  ///
  /// In en, this message translates to:
  /// **'No Health data for these days yet'**
  String get healthCardNoData;

  /// No description provided for @healthCardSessions.
  ///
  /// In en, this message translates to:
  /// **'Sessions'**
  String get healthCardSessions;

  /// No description provided for @healthCardNoSessions.
  ///
  /// In en, this message translates to:
  /// **'No sessions recorded for this day'**
  String get healthCardNoSessions;

  /// No description provided for @notificationSleepHours.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 hour} other{{count} hours}}'**
  String notificationSleepHours(num count);

  /// No description provided for @notificationSleepMinutes.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 minute} other{{count} minutes}}'**
  String notificationSleepMinutes(num count);

  /// No description provided for @notificationSleepHoursAndMinutes.
  ///
  /// In en, this message translates to:
  /// **'{hours} and {minutes}'**
  String notificationSleepHoursAndMinutes(Object hours, Object minutes);

  /// No description provided for @notificationSleepBedtimeSoon.
  ///
  /// In en, this message translates to:
  /// **'Get ready to sleep, your bedtime is in {countdown}.|Time to wind down, your bedtime is in {countdown}.|Start your evening routine, lights out in {countdown}.|Almost bedtime! Only {countdown} until {time}.'**
  String notificationSleepBedtimeSoon(Object countdown, Object time);

  /// No description provided for @notificationSleepBedtime.
  ///
  /// In en, this message translates to:
  /// **'Just a reminder to go to sleep early tonight.|Your bedtime goal is {time}. Start winding down.|An early night tonight makes tomorrow easier.|Put your phone away soon, your bedtime is {time}.'**
  String notificationSleepBedtime(Object time);

  /// No description provided for @notificationSleepWakeUp.
  ///
  /// In en, this message translates to:
  /// **'Good morning! Your wake-up goal is {time}.|Time to get up, your goal is {time}. You\'ve got this!|Rise and shine, a calm early start is worth it.|Just a reminder to wake up early, your goal is {time}.'**
  String notificationSleepWakeUp(Object time);

  /// No description provided for @notificationSleepGoal.
  ///
  /// In en, this message translates to:
  /// **'Aim for {goal} of sleep tonight.|Head to bed on time to get your full {goal} of sleep tonight.|Your goal is {goal} of sleep tonight. Start winding down.|Protect your sleep tonight, {goal} is the target.'**
  String notificationSleepGoal(Object goal);

  /// No description provided for @notificationSleepGoalProgress.
  ///
  /// In en, this message translates to:
  /// **'You slept {slept} of your {goal} goal. Aim for an earlier night tonight.|You\'re at {slept} out of {goal} of sleep. Make tonight count.'**
  String notificationSleepGoalProgress(Object goal, Object slept);

  /// No description provided for @notificationHealthStepsStart.
  ///
  /// In en, this message translates to:
  /// **'Time to get moving, your goal is {goal} today.|A walk now brings you closer to {goal}.|Every step counts, aim for {goal} today.|Stretch your legs, {goal} is waiting.'**
  String notificationHealthStepsStart(Object goal);

  /// No description provided for @notificationHealthStepsProgress.
  ///
  /// In en, this message translates to:
  /// **'You\'re at {progress}. Just {remaining} to go!|{remaining} left to reach your goal, keep walking.|Nice progress, {progress} so far. A short walk finishes it.'**
  String notificationHealthStepsProgress(Object progress, Object remaining);

  /// No description provided for @notificationHealthActiveCaloriesStart.
  ///
  /// In en, this message translates to:
  /// **'Get your body moving, today\'s goal is {goal} burned.|A workout or brisk walk gets you to {goal}.|Time to burn some energy, your goal is {goal}.|Move a little now, {goal} is the target today.'**
  String notificationHealthActiveCaloriesStart(Object goal);

  /// No description provided for @notificationHealthActiveCaloriesProgress.
  ///
  /// In en, this message translates to:
  /// **'You\'ve burned {progress} so far. Only {remaining} more!|{remaining} left to hit your goal, keep moving.|Great work, {progress} burned. Finish strong!'**
  String notificationHealthActiveCaloriesProgress(
    Object progress,
    Object remaining,
  );

  /// No description provided for @notificationHealthTotalCaloriesStart.
  ///
  /// In en, this message translates to:
  /// **'Your total calorie goal for today is {goal}. Stay on the move!|Keep moving today, the total target is {goal}.|Today\'s total energy target: {goal}. A little movement helps.'**
  String notificationHealthTotalCaloriesStart(Object goal);

  /// No description provided for @notificationHealthTotalCaloriesProgress.
  ///
  /// In en, this message translates to:
  /// **'You\'ve reached {progress} today, {remaining} to go.|{remaining} left to reach today\'s calorie goal.|Good pace, {progress} so far. Keep it going!'**
  String notificationHealthTotalCaloriesProgress(
    Object progress,
    Object remaining,
  );

  /// No description provided for @notificationHealthMindfulnessStart.
  ///
  /// In en, this message translates to:
  /// **'Take {goal} to breathe and reset.|A short mindful break of {goal} is all you need.|Pause for {goal} of mindfulness today.|Your mind deserves {goal} of calm.'**
  String notificationHealthMindfulnessStart(Object goal);

  /// No description provided for @notificationHealthMindfulnessProgress.
  ///
  /// In en, this message translates to:
  /// **'{progress} of mindfulness so far. {remaining} more to reach your goal.|{remaining} of calm left to reach your goal.'**
  String notificationHealthMindfulnessProgress(
    Object progress,
    Object remaining,
  );

  /// No description provided for @notificationHealthActivityStart.
  ///
  /// In en, this message translates to:
  /// **'Get {goal} of activity today. A brisk walk counts.|Aim for {goal} of exercise today, any movement counts.|Time to move, your activity goal is {goal}.|Keep moving, today\'s goal is {goal} of activity.'**
  String notificationHealthActivityStart(Object goal);

  /// No description provided for @notificationHealthActivityProgress.
  ///
  /// In en, this message translates to:
  /// **'{progress} of activity so far. {remaining} more to reach your goal.|{remaining} of activity left, keep moving!|Nice, {progress} active today. Only {remaining} to go.'**
  String notificationHealthActivityProgress(Object progress, Object remaining);

  /// No description provided for @notificationHealthWorkoutStart.
  ///
  /// In en, this message translates to:
  /// **'{activity}: your goal today is {goal}.|{activity} is on the plan today, aim for {goal}.|{activity} goal for today: {goal}. Let\'s go!|{activity} time! Your goal is {goal}.'**
  String notificationHealthWorkoutStart(Object activity, Object goal);

  /// No description provided for @notificationHealthWorkoutProgress.
  ///
  /// In en, this message translates to:
  /// **'{activity}: you\'re at {progress}, {remaining} to go!|{activity} progress: {progress}. Keep going, {remaining} left.|{activity}: only {remaining} left to reach your goal.'**
  String notificationHealthWorkoutProgress(
    Object activity,
    Object progress,
    Object remaining,
  );

  /// No description provided for @notificationHealthNudgeWalking.
  ///
  /// In en, this message translates to:
  /// **'Time to lace up and go for a walk.|Fresh air and a walk will do you good.'**
  String get notificationHealthNudgeWalking;

  /// No description provided for @notificationHealthNudgeRunning.
  ///
  /// In en, this message translates to:
  /// **'Lace up your shoes, time for a run.|Time to hit the road for a run.'**
  String get notificationHealthNudgeRunning;

  /// No description provided for @notificationHealthNudgeCycling.
  ///
  /// In en, this message translates to:
  /// **'Grab your bike, time for a ride.|Time to get on your bike.'**
  String get notificationHealthNudgeCycling;

  /// No description provided for @notificationHealthNudgeSwimming.
  ///
  /// In en, this message translates to:
  /// **'Time to hit the pool.|Grab your swimsuit, a swim is waiting.'**
  String get notificationHealthNudgeSwimming;

  /// No description provided for @notificationHealthNudgeHiking.
  ///
  /// In en, this message translates to:
  /// **'The trails are calling, time for a hike.|Time to hit the trail.'**
  String get notificationHealthNudgeHiking;

  /// No description provided for @notificationHealthNudgeFlexibility.
  ///
  /// In en, this message translates to:
  /// **'Take a moment to stretch and loosen up.|Time to stretch it out.'**
  String get notificationHealthNudgeFlexibility;

  /// No description provided for @notificationHealthNudgeDancing.
  ///
  /// In en, this message translates to:
  /// **'Put on some music and dance.|Time to move to the music.'**
  String get notificationHealthNudgeDancing;

  /// No description provided for @notificationHealthNudgeRowing.
  ///
  /// In en, this message translates to:
  /// **'Time to hit the water and row.|Grab the oars, a rowing session is waiting.'**
  String get notificationHealthNudgeRowing;

  /// No description provided for @healthEditedManually.
  ///
  /// In en, this message translates to:
  /// **'Edited manually'**
  String get healthEditedManually;

  /// No description provided for @healthUseSourceValues.
  ///
  /// In en, this message translates to:
  /// **'Use {source} values'**
  String healthUseSourceValues(Object source);

  /// No description provided for @healthOverrideNoticeTitle.
  ///
  /// In en, this message translates to:
  /// **'{source} is paused for this day'**
  String healthOverrideNoticeTitle(Object source);

  /// No description provided for @healthOverrideNoticeBody.
  ///
  /// In en, this message translates to:
  /// **'You changed this progress yourself, so Habitt won\'t overwrite it with {source} data for this day. Your number stays exactly as you entered it.\n\nWant {source} back? Tap \"Use {source} values\" on this habit.'**
  String healthOverrideNoticeBody(Object source);

  /// No description provided for @healthOverrideNoticeUnderstood.
  ///
  /// In en, this message translates to:
  /// **'Understood'**
  String get healthOverrideNoticeUnderstood;

  /// No description provided for @premadeHealthSyncTitle.
  ///
  /// In en, this message translates to:
  /// **'Sync with {source}?'**
  String premadeHealthSyncTitle(Object source);

  /// No description provided for @premadeHealthSyncDesc.
  ///
  /// In en, this message translates to:
  /// **'Habitt can read {source} to sync your data and complete this habit for you.'**
  String premadeHealthSyncDesc(Object source);

  /// No description provided for @premadeHealthSyncAccept.
  ///
  /// In en, this message translates to:
  /// **'Use {source}'**
  String premadeHealthSyncAccept(Object source);

  /// No description provided for @premadeHealthSyncDecline.
  ///
  /// In en, this message translates to:
  /// **'Track manually'**
  String get premadeHealthSyncDecline;

  /// No description provided for @healthNoRecentDataHintIos.
  ///
  /// In en, this message translates to:
  /// **'No {source} data for the last few days. If you didn\'t allow Habitt access, open Settings → Health → Data Access & Devices → Habitt and turn on the data it needs.'**
  String healthNoRecentDataHintIos(Object source);

  /// No description provided for @healthOpenSettings.
  ///
  /// In en, this message translates to:
  /// **'Open Settings'**
  String get healthOpenSettings;

  /// No description provided for @premadeHealthSettingDesc.
  ///
  /// In en, this message translates to:
  /// **'Whether {source} is enabled automatically for new habits that support it.'**
  String premadeHealthSettingDesc(Object source);

  /// No description provided for @healthAccessLostMessage.
  ///
  /// In en, this message translates to:
  /// **'Syncing with {source} no longer works because Habitt doesn\'t have permission. Your Health habits won\'t update until you allow access in Settings.'**
  String healthAccessLostMessage(Object source);

  /// No description provided for @separateOptionalHabits.
  ///
  /// In en, this message translates to:
  /// **'Separate optional habits'**
  String get separateOptionalHabits;

  /// No description provided for @separateOptionalHabitsDesc.
  ///
  /// In en, this message translates to:
  /// **'Optional habits move out of their categories into their own section at the bottom, which you can collapse.'**
  String get separateOptionalHabitsDesc;

  /// No description provided for @strengthOverTime.
  ///
  /// In en, this message translates to:
  /// **'Strength over time'**
  String get strengthOverTime;

  /// No description provided for @strengthChartNotEnoughData.
  ///
  /// In en, this message translates to:
  /// **'Keep going. Your strength trend shows up after a couple of days.'**
  String get strengthChartNotEnoughData;

  /// No description provided for @habitAgeStartedToday.
  ///
  /// In en, this message translates to:
  /// **'Started today, good luck!'**
  String get habitAgeStartedToday;

  /// No description provided for @statsRange7Days.
  ///
  /// In en, this message translates to:
  /// **'7D'**
  String get statsRange7Days;

  /// No description provided for @statsRange30Days.
  ///
  /// In en, this message translates to:
  /// **'30D'**
  String get statsRange30Days;

  /// No description provided for @statsRangeAll.
  ///
  /// In en, this message translates to:
  /// **'ALL'**
  String get statsRangeAll;

  /// No description provided for @noHabitsScheduledToday.
  ///
  /// In en, this message translates to:
  /// **'No habits scheduled for today'**
  String get noHabitsScheduledToday;

  /// No description provided for @noHabitsScheduledDay.
  ///
  /// In en, this message translates to:
  /// **'No habits scheduled for this day'**
  String get noHabitsScheduledDay;

  /// No description provided for @noTimedHabitsToday.
  ///
  /// In en, this message translates to:
  /// **'None of today\'s habits have a time interval'**
  String get noTimedHabitsToday;

  /// No description provided for @noTimedHabitsDay.
  ///
  /// In en, this message translates to:
  /// **'None of this day\'s habits have a time interval'**
  String get noTimedHabitsDay;

  /// No description provided for @habitAgeCardTitle.
  ///
  /// In en, this message translates to:
  /// **'Doing this for'**
  String get habitAgeCardTitle;

  /// No description provided for @habitAgeCardNew.
  ///
  /// In en, this message translates to:
  /// **'Just started'**
  String get habitAgeCardNew;

  /// No description provided for @habitAgeCardYearsMonthsDays.
  ///
  /// In en, this message translates to:
  /// **'{years}y {months}m {days}d'**
  String habitAgeCardYearsMonthsDays(Object years, Object months, Object days);

  /// No description provided for @habitAgeMilestoneStarting.
  ///
  /// In en, this message translates to:
  /// **'Just getting started'**
  String get habitAgeMilestoneStarting;

  /// No description provided for @habitAgeMilestoneRhythm.
  ///
  /// In en, this message translates to:
  /// **'Finding your rhythm'**
  String get habitAgeMilestoneRhythm;

  /// No description provided for @habitAgeMilestoneRoutine.
  ///
  /// In en, this message translates to:
  /// **'This is turning into a routine'**
  String get habitAgeMilestoneRoutine;

  /// No description provided for @habitAgeMilestoneImpressive.
  ///
  /// In en, this message translates to:
  /// **'Impressive!'**
  String get habitAgeMilestoneImpressive;

  /// No description provided for @habitAgeMilestoneOutstanding.
  ///
  /// In en, this message translates to:
  /// **'Outstanding!'**
  String get habitAgeMilestoneOutstanding;

  /// No description provided for @habitAgeMilestoneDedication.
  ///
  /// In en, this message translates to:
  /// **'A full year. That\'s dedication!'**
  String get habitAgeMilestoneDedication;

  /// No description provided for @habitAgeMilestoneLegendary.
  ///
  /// In en, this message translates to:
  /// **'Legendary consistency!'**
  String get habitAgeMilestoneLegendary;

  /// No description provided for @back.
  ///
  /// In en, this message translates to:
  /// **'Back'**
  String get back;

  /// No description provided for @setDaySchedule.
  ///
  /// In en, this message translates to:
  /// **'Set day schedule'**
  String get setDaySchedule;

  /// No description provided for @daySchedule.
  ///
  /// In en, this message translates to:
  /// **'Day schedule'**
  String get daySchedule;

  /// No description provided for @daySchedulePrompt.
  ///
  /// In en, this message translates to:
  /// **'Set when this habit should happen during the day'**
  String get daySchedulePrompt;

  /// No description provided for @noFixedTime.
  ///
  /// In en, this message translates to:
  /// **'No fixed time'**
  String get noFixedTime;

  /// No description provided for @habitAppearsInSection.
  ///
  /// In en, this message translates to:
  /// **'Habit appears in the {section} section'**
  String habitAppearsInSection(String section);

  /// No description provided for @specificTime.
  ///
  /// In en, this message translates to:
  /// **'Specific time'**
  String get specificTime;

  /// No description provided for @specificTimeDesc.
  ///
  /// In en, this message translates to:
  /// **'Schedule at an exact time'**
  String get specificTimeDesc;

  /// No description provided for @timeRange.
  ///
  /// In en, this message translates to:
  /// **'Time range'**
  String get timeRange;

  /// No description provided for @timeRangeDesc.
  ///
  /// In en, this message translates to:
  /// **'Schedule with a start and end time'**
  String get timeRangeDesc;

  /// No description provided for @setStartTime.
  ///
  /// In en, this message translates to:
  /// **'Set start time'**
  String get setStartTime;

  /// No description provided for @setEndTime.
  ///
  /// In en, this message translates to:
  /// **'Set end time'**
  String get setEndTime;

  /// No description provided for @setTimeRange.
  ///
  /// In en, this message translates to:
  /// **'Set time range'**
  String get setTimeRange;

  /// No description provided for @startTimeLabel.
  ///
  /// In en, this message translates to:
  /// **'Start time:'**
  String get startTimeLabel;

  /// No description provided for @endTimeLabel.
  ///
  /// In en, this message translates to:
  /// **'End time:'**
  String get endTimeLabel;

  /// No description provided for @startsAt.
  ///
  /// In en, this message translates to:
  /// **'Starts at:'**
  String get startsAt;

  /// No description provided for @endsAt.
  ///
  /// In en, this message translates to:
  /// **'Ends at:'**
  String get endsAt;

  /// No description provided for @timeRangeSameTimes.
  ///
  /// In en, this message translates to:
  /// **'Start and end time can\'t be the same'**
  String get timeRangeSameTimes;

  /// No description provided for @showIfMissed.
  ///
  /// In en, this message translates to:
  /// **'Show again if missed'**
  String get showIfMissed;

  /// No description provided for @showIfMissedDesc.
  ///
  /// In en, this message translates to:
  /// **'If you miss a scheduled day, keep showing this habit every day until you complete it, then repeat the interval from that day'**
  String get showIfMissedDesc;

  /// No description provided for @supportBannerText.
  ///
  /// In en, this message translates to:
  /// **'No ads and no tracking. Your support keeps Habitt going.'**
  String get supportBannerText;

  /// No description provided for @supportSeeWays.
  ///
  /// In en, this message translates to:
  /// **'See ways to support'**
  String get supportSeeWays;

  /// No description provided for @supportAlreadyDonated.
  ///
  /// In en, this message translates to:
  /// **'I already donated'**
  String get supportAlreadyDonated;

  /// No description provided for @supportBannerDismiss.
  ///
  /// In en, this message translates to:
  /// **'Dismiss'**
  String get supportBannerDismiss;

  /// No description provided for @supporterThankYouTitle.
  ///
  /// In en, this message translates to:
  /// **'Thank you for supporting Habitt'**
  String get supporterThankYouTitle;

  /// No description provided for @supportMilestoneText.
  ///
  /// In en, this message translates to:
  /// **'Enjoying your streak? Your support keeps Habitt going.'**
  String get supportMilestoneText;

  /// No description provided for @themeSettingTitle.
  ///
  /// In en, this message translates to:
  /// **'Theme'**
  String get themeSettingTitle;

  /// No description provided for @themeNameHabitt.
  ///
  /// In en, this message translates to:
  /// **'Habitt'**
  String get themeNameHabitt;

  /// No description provided for @themeNameLagoon.
  ///
  /// In en, this message translates to:
  /// **'Lagoon'**
  String get themeNameLagoon;

  /// No description provided for @themeNameOcean.
  ///
  /// In en, this message translates to:
  /// **'Ocean'**
  String get themeNameOcean;

  /// No description provided for @themeNameIndigo.
  ///
  /// In en, this message translates to:
  /// **'Indigo'**
  String get themeNameIndigo;

  /// No description provided for @themeNameViolet.
  ///
  /// In en, this message translates to:
  /// **'Violet'**
  String get themeNameViolet;

  /// No description provided for @themeNameOrchid.
  ///
  /// In en, this message translates to:
  /// **'Orchid'**
  String get themeNameOrchid;

  /// No description provided for @supportSheetTitle.
  ///
  /// In en, this message translates to:
  /// **'Support Habitt'**
  String get supportSheetTitle;

  /// No description provided for @supportSheetDesc.
  ///
  /// In en, this message translates to:
  /// **'Google Drive backup is free for everyone. Supporters help keep Habitt going.'**
  String get supportSheetDesc;

  /// No description provided for @supportSheetDescApple.
  ///
  /// In en, this message translates to:
  /// **'Google Drive and iCloud backup are free for everyone. Supporters help keep Habitt going.'**
  String get supportSheetDescApple;

  /// No description provided for @supportNotNow.
  ///
  /// In en, this message translates to:
  /// **'Not now'**
  String get supportNotNow;

  /// No description provided for @supportHabittRow.
  ///
  /// In en, this message translates to:
  /// **'Support Habitt'**
  String get supportHabittRow;

  /// No description provided for @notificationsOffInSystemTitle.
  ///
  /// In en, this message translates to:
  /// **'Notifications are turned off'**
  String get notificationsOffInSystemTitle;

  /// No description provided for @notificationsOffInSystemDesc.
  ///
  /// In en, this message translates to:
  /// **'Habitt can\'t send reminders because notifications are turned off for it in your device settings.'**
  String get notificationsOffInSystemDesc;

  /// No description provided for @openSettings.
  ///
  /// In en, this message translates to:
  /// **'Open settings'**
  String get openSettings;

  /// No description provided for @pausedTag.
  ///
  /// In en, this message translates to:
  /// **'Paused'**
  String get pausedTag;

  /// No description provided for @tomorrow.
  ///
  /// In en, this message translates to:
  /// **'Tomorrow'**
  String get tomorrow;

  /// No description provided for @dayMonthLabel.
  ///
  /// In en, this message translates to:
  /// **'{day}{daySuffix} {month}'**
  String dayMonthLabel(String day, String daySuffix, String month);

  /// No description provided for @dayMonthYearLabel.
  ///
  /// In en, this message translates to:
  /// **'{day}{daySuffix} {month} {year}'**
  String dayMonthYearLabel(
    String day,
    String daySuffix,
    String month,
    String year,
  );

  /// No description provided for @nextScheduledTitle.
  ///
  /// In en, this message translates to:
  /// **'Next scheduled'**
  String get nextScheduledTitle;

  /// No description provided for @nextResetTitle.
  ///
  /// In en, this message translates to:
  /// **'Next reset'**
  String get nextResetTitle;

  /// No description provided for @dateWithTimeLabel.
  ///
  /// In en, this message translates to:
  /// **'{date}, {time}'**
  String dateWithTimeLabel(String date, String time);

  /// No description provided for @weeklyResetInfo.
  ///
  /// In en, this message translates to:
  /// **'Weekly progress resets every Monday.\nYour overall goal and streak won\'t be affected.'**
  String get weeklyResetInfo;

  /// No description provided for @monthlyResetInfo.
  ///
  /// In en, this message translates to:
  /// **'Monthly progress resets on the 1st of every month.\nYour overall goal and streak won\'t be affected.'**
  String get monthlyResetInfo;

  /// No description provided for @ok.
  ///
  /// In en, this message translates to:
  /// **'Ok'**
  String get ok;

  /// No description provided for @scheduleReminderTitle.
  ///
  /// In en, this message translates to:
  /// **'Update your reminder?'**
  String get scheduleReminderTitle;

  /// No description provided for @scheduleReminderDescReplace.
  ///
  /// In en, this message translates to:
  /// **'Your current reminders will be replaced by a single reminder at the time you choose.'**
  String get scheduleReminderDescReplace;

  /// No description provided for @scheduleReminderDescAdd.
  ///
  /// In en, this message translates to:
  /// **'Pick when you want to be reminded about this habit.'**
  String get scheduleReminderDescAdd;

  /// No description provided for @scheduleReminderDescOff.
  ///
  /// In en, this message translates to:
  /// **'Reminders are off for this habit. Choosing a time turns them on with a single reminder.'**
  String get scheduleReminderDescOff;

  /// No description provided for @scheduleReminderAtTime.
  ///
  /// In en, this message translates to:
  /// **'At the exact time'**
  String get scheduleReminderAtTime;

  /// No description provided for @scheduleReminderAtStart.
  ///
  /// In en, this message translates to:
  /// **'At the start time'**
  String get scheduleReminderAtStart;

  /// No description provided for @scheduleReminderMinutesBefore.
  ///
  /// In en, this message translates to:
  /// **'{minutes} minutes before'**
  String scheduleReminderMinutesBefore(int minutes);

  /// No description provided for @requestFeature.
  ///
  /// In en, this message translates to:
  /// **'Request a feature'**
  String get requestFeature;

  /// No description provided for @premadeHealthSyncAllow.
  ///
  /// In en, this message translates to:
  /// **'You need to allow {source} access for syncing to work.'**
  String premadeHealthSyncAllow(Object source);

  /// No description provided for @healthDeviceTitle.
  ///
  /// In en, this message translates to:
  /// **'Health sync from'**
  String get healthDeviceTitle;

  /// No description provided for @healthDeviceThisDevice.
  ///
  /// In en, this message translates to:
  /// **'This device'**
  String get healthDeviceThisDevice;

  /// No description provided for @healthDeviceIosOnlyNote.
  ///
  /// In en, this message translates to:
  /// **'Activity and Mindfulness habits only sync from an iPhone.'**
  String get healthDeviceIosOnlyNote;

  /// No description provided for @healthCardFromDevice.
  ///
  /// In en, this message translates to:
  /// **'From {device}'**
  String healthCardFromDevice(Object device);

  /// No description provided for @backupFoundDescICloud.
  ///
  /// In en, this message translates to:
  /// **'Your iCloud has a backup. Which data do you want to keep? Syncing won’t start until you choose an option.'**
  String get backupFoundDescICloud;

  /// No description provided for @useThisDevice.
  ///
  /// In en, this message translates to:
  /// **'Use this device'**
  String get useThisDevice;

  /// No description provided for @useThisDeviceDesc.
  ///
  /// In en, this message translates to:
  /// **'Replaces the {cloud} backup with the habits on this device'**
  String useThisDeviceDesc(String cloud);

  /// Option title; {cloud} is Google Drive or iCloud
  ///
  /// In en, this message translates to:
  /// **'Use {cloud}'**
  String useCloud(String cloud);

  /// No description provided for @useCloudDesc.
  ///
  /// In en, this message translates to:
  /// **'Replaces the habits on this device with the backup'**
  String get useCloudDesc;

  /// No description provided for @mergeBoth.
  ///
  /// In en, this message translates to:
  /// **'Merge both'**
  String get mergeBoth;

  /// No description provided for @replaceCloudBackupTitle.
  ///
  /// In en, this message translates to:
  /// **'Replace the existing backup?'**
  String get replaceCloudBackupTitle;

  /// No description provided for @replaceCloudBackupDesc.
  ///
  /// In en, this message translates to:
  /// **'The existing backup in {cloud} will be permanently deleted and replaced with the data on this device. This action cannot be undone.'**
  String replaceCloudBackupDesc(String cloud);

  /// No description provided for @replaceCloudBackup.
  ///
  /// In en, this message translates to:
  /// **'Replace backup'**
  String get replaceCloudBackup;

  /// No description provided for @overwriteLocalDataDescWithDate.
  ///
  /// In en, this message translates to:
  /// **'Are you sure you want to overwrite your local data with the most recent backup ({date})? This action cannot be undone.'**
  String overwriteLocalDataDescWithDate(String date);

  /// No description provided for @healthForeignMetricOffTitle.
  ///
  /// In en, this message translates to:
  /// **'Turn off Health sync?'**
  String get healthForeignMetricOffTitle;

  /// No description provided for @healthForeignMetricOffDesc.
  ///
  /// In en, this message translates to:
  /// **'{metric} can\'t be read on this phone, so you won\'t be able to turn it back on from here.'**
  String healthForeignMetricOffDesc(String metric);

  /// No description provided for @healthForeignMetricOffConfirm.
  ///
  /// In en, this message translates to:
  /// **'Turn off'**
  String get healthForeignMetricOffConfirm;

  /// No description provided for @healthDeviceUnavailableInfo.
  ///
  /// In en, this message translates to:
  /// **'{source} isn\'t available on this phone, so it can\'t read Health.'**
  String healthDeviceUnavailableInfo(String source);

  /// No description provided for @healthDeviceIosOnlyBlocked.
  ///
  /// In en, this message translates to:
  /// **'Activity and Mindfulness habits can\'t be tracked on Android. Keep an iPhone as the Health sync device for them to sync.'**
  String get healthDeviceIosOnlyBlocked;

  /// No description provided for @healthRestoreOfferTitle.
  ///
  /// In en, this message translates to:
  /// **'Sync Health habits from this phone?'**
  String get healthRestoreOfferTitle;

  /// No description provided for @healthRestoreOfferDesc.
  ///
  /// In en, this message translates to:
  /// **'Your restored habits are linked to Health. This phone can keep them updated from {source}.'**
  String healthRestoreOfferDesc(String source);

  /// No description provided for @healthRestoreNoneDesc.
  ///
  /// In en, this message translates to:
  /// **'Your Health habits keep their data and can be edited by hand, but they won\'t update from Health on this phone.'**
  String get healthRestoreNoneDesc;

  /// No description provided for @healthRestoreSyncHere.
  ///
  /// In en, this message translates to:
  /// **'Sync'**
  String get healthRestoreSyncHere;

  /// No description provided for @healthDeviceSwitchAnyway.
  ///
  /// In en, this message translates to:
  /// **'Switch anyway'**
  String get healthDeviceSwitchAnyway;

  /// No description provided for @healthRestoreIosOnlyDesc.
  ///
  /// In en, this message translates to:
  /// **'These habits are Apple Health exclusive. They can\'t be synced on this phone.'**
  String get healthRestoreIosOnlyDesc;

  /// No description provided for @healthSourceUnavailableTitle.
  ///
  /// In en, this message translates to:
  /// **'{source} unavailable'**
  String healthSourceUnavailableTitle(String source);

  /// No description provided for @healthRestoreAppleHealthOnly.
  ///
  /// In en, this message translates to:
  /// **'Apple Health only'**
  String get healthRestoreAppleHealthOnly;

  /// No description provided for @alarmRingingChannelName.
  ///
  /// In en, this message translates to:
  /// **'Ringing alarms'**
  String get alarmRingingChannelName;

  /// No description provided for @alarmSilenceAction.
  ///
  /// In en, this message translates to:
  /// **'Silence'**
  String get alarmSilenceAction;

  /// No description provided for @alarmSettingsTitle.
  ///
  /// In en, this message translates to:
  /// **'Alarms'**
  String get alarmSettingsTitle;

  /// No description provided for @alarmDndTitle.
  ///
  /// In en, this message translates to:
  /// **'Ring through DND'**
  String get alarmDndTitle;

  /// No description provided for @alarmDndDesc.
  ///
  /// In en, this message translates to:
  /// **'If enabled, alarms will ring through Do not Disturb mode.'**
  String get alarmDndDesc;

  /// No description provided for @alarmDndDialogTitle.
  ///
  /// In en, this message translates to:
  /// **'Ring through DND?'**
  String get alarmDndDialogTitle;

  /// No description provided for @alarmDndDialogTip.
  ///
  /// In en, this message translates to:
  /// **'You can change this anytime in Notification settings.'**
  String get alarmDndDialogTip;

  /// Home screen widget: shown when every habit today is done
  ///
  /// In en, this message translates to:
  /// **'Day complete'**
  String get widgetDayComplete;

  /// No description provided for @widgetDayCompleteBody.
  ///
  /// In en, this message translates to:
  /// **'All habits done. See you tomorrow.'**
  String get widgetDayCompleteBody;

  /// No description provided for @widgetNothingToday.
  ///
  /// In en, this message translates to:
  /// **'Nothing scheduled today'**
  String get widgetNothingToday;

  /// No description provided for @widgetStartStreak.
  ///
  /// In en, this message translates to:
  /// **'Complete every habit today to start a streak'**
  String get widgetStartStreak;

  /// Name of the Streak home screen widget in the system widget picker
  ///
  /// In en, this message translates to:
  /// **'Streak'**
  String get widgetStreakName;

  /// No description provided for @widgetStreakDescription.
  ///
  /// In en, this message translates to:
  /// **'Your perfect-days streak and how it\'s doing.'**
  String get widgetStreakDescription;

  /// No description provided for @widgetStreakWeekName.
  ///
  /// In en, this message translates to:
  /// **'Streak week'**
  String get widgetStreakWeekName;

  /// No description provided for @widgetStreakWeekDescription.
  ///
  /// In en, this message translates to:
  /// **'Your streak with the last 7 days.'**
  String get widgetStreakWeekDescription;

  /// No description provided for @widgetTodayRingName.
  ///
  /// In en, this message translates to:
  /// **'Today ring'**
  String get widgetTodayRingName;

  /// No description provided for @widgetTodayRingDescription.
  ///
  /// In en, this message translates to:
  /// **'Today\'s habits as one ring, filling as you go.'**
  String get widgetTodayRingDescription;

  /// No description provided for @widgetUpNextName.
  ///
  /// In en, this message translates to:
  /// **'Up next'**
  String get widgetUpNextName;

  /// No description provided for @widgetUpNextDescription.
  ///
  /// In en, this message translates to:
  /// **'The habits for this part of the day, with your streak.'**
  String get widgetUpNextDescription;

  /// Under a streak count of 1, e.g. on the home page streak card and the widgets: '1 day streak'
  ///
  /// In en, this message translates to:
  /// **'day streak'**
  String get dayStreakLabel;

  /// Under a streak count other than 1: '12 days streak'
  ///
  /// In en, this message translates to:
  /// **'days streak'**
  String get daysStreakLabel;

  /// No description provided for @goalCheckInTitle.
  ///
  /// In en, this message translates to:
  /// **'Your weekly check-in'**
  String get goalCheckInTitle;

  /// No description provided for @goalCheckInAllSet.
  ///
  /// In en, this message translates to:
  /// **'All set for this week'**
  String get goalCheckInAllSet;

  /// No description provided for @goalCheckInSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Based on what you logged in the last 2 weeks'**
  String get goalCheckInSubtitle;

  /// No description provided for @goalCheckInApplyAll.
  ///
  /// In en, this message translates to:
  /// **'Apply all'**
  String get goalCheckInApplyAll;

  /// No description provided for @goalCheckInNotNow.
  ///
  /// In en, this message translates to:
  /// **'Not now'**
  String get goalCheckInNotNow;

  /// No description provided for @goalCheckInUndo.
  ///
  /// In en, this message translates to:
  /// **'Undo'**
  String get goalCheckInUndo;

  /// No description provided for @goalCheckInSkipped.
  ///
  /// In en, this message translates to:
  /// **'Not for 2 weeks'**
  String get goalCheckInSkipped;

  /// No description provided for @goalCheckInReasonLower.
  ///
  /// In en, this message translates to:
  /// **'Goal met {met} of {total} days, you usually stop near {value}'**
  String goalCheckInReasonLower(int met, int total, String value);

  /// No description provided for @goalCheckInReasonLighter.
  ///
  /// In en, this message translates to:
  /// **'{count} lighter days lately, you usually reach {value}'**
  String goalCheckInReasonLighter(int count, String value);

  /// No description provided for @goalCheckInReasonRaise.
  ///
  /// In en, this message translates to:
  /// **'Past your goal {count} of {total} days'**
  String goalCheckInReasonRaise(int count, int total);

  /// No description provided for @lighterDayTitle.
  ///
  /// In en, this message translates to:
  /// **'Not a {goal} day?'**
  String lighterDayTitle(String goal);

  /// No description provided for @lighterDayDescPartial.
  ///
  /// In en, this message translates to:
  /// **'You did {done} of {goal}. Lower today\'s goal and make your streak grow.'**
  String lighterDayDescPartial(String done, String goal);

  /// No description provided for @lighterDayTitleZero.
  ///
  /// In en, this message translates to:
  /// **'A short one today?'**
  String get lighterDayTitleZero;

  /// No description provided for @lighterDayDescZeroMissed.
  ///
  /// In en, this message translates to:
  /// **'You missed {habit} yesterday. A shorter session still counts as completed.'**
  String lighterDayDescZeroMissed(String habit);

  /// No description provided for @lighterDayDescZero.
  ///
  /// In en, this message translates to:
  /// **'A shorter session still counts as completed.'**
  String get lighterDayDescZero;

  /// No description provided for @lighterDayStreakTitle.
  ///
  /// In en, this message translates to:
  /// **'Your {count}-day streak ends tonight'**
  String lighterDayStreakTitle(int count);

  /// No description provided for @lighterDayStreakDesc.
  ///
  /// In en, this message translates to:
  /// **'Even {value} keeps it going.'**
  String lighterDayStreakDesc(String value);

  /// No description provided for @lighterDayUsualGoal.
  ///
  /// In en, this message translates to:
  /// **'Usual goal'**
  String get lighterDayUsualGoal;

  /// No description provided for @lighterDayToday.
  ///
  /// In en, this message translates to:
  /// **'Today'**
  String get lighterDayToday;

  /// No description provided for @lighterDayDoneOption.
  ///
  /// In en, this message translates to:
  /// **'{value} · done'**
  String lighterDayDoneOption(String value);

  /// No description provided for @lighterDayKeep.
  ///
  /// In en, this message translates to:
  /// **'Keep {value}'**
  String lighterDayKeep(String value);

  /// No description provided for @lighterDaySetTo.
  ///
  /// In en, this message translates to:
  /// **'Set to {value}'**
  String lighterDaySetTo(String value);

  /// No description provided for @lighterDayCountIt.
  ///
  /// In en, this message translates to:
  /// **'Count it'**
  String get lighterDayCountIt;

  /// No description provided for @lighterDaysLeft.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =0{No lighter days left this week} =1{1 lighter day left this week} other{{count} lighter days left this week}}'**
  String lighterDaysLeft(int count);

  /// No description provided for @saveStreakTitle.
  ///
  /// In en, this message translates to:
  /// **'Log any amount to keep your {count}-day streak'**
  String saveStreakTitle(int count);

  /// No description provided for @saveStreakDesc.
  ///
  /// In en, this message translates to:
  /// **'You\'ve used this week\'s lighter days. Any progress today keeps your streak alive.'**
  String get saveStreakDesc;

  /// No description provided for @saveStreakLog.
  ///
  /// In en, this message translates to:
  /// **'Log progress'**
  String get saveStreakLog;

  /// No description provided for @lighterDayUsualGoalNote.
  ///
  /// In en, this message translates to:
  /// **'Usual goal {value}'**
  String lighterDayUsualGoalNote(String value);

  /// No description provided for @goalCheckInNotifTitle.
  ///
  /// In en, this message translates to:
  /// **'{habit}: {done} of {goal}'**
  String goalCheckInNotifTitle(String habit, String done, String goal);

  /// No description provided for @goalCheckInNotifBody.
  ///
  /// In en, this message translates to:
  /// **'Not a {goal} day? Lower today\'s goal and your streak can still grow.'**
  String goalCheckInNotifBody(String goal);

  /// No description provided for @goalCheckInNotifBodyZero.
  ///
  /// In en, this message translates to:
  /// **'A short one still counts as completed. Pick a smaller goal for today.'**
  String get goalCheckInNotifBodyZero;

  /// No description provided for @goalCheckInNotifStreakBody.
  ///
  /// In en, this message translates to:
  /// **'Your {count}-day streak ends tonight. Even a little keeps it going.'**
  String goalCheckInNotifStreakBody(int count);

  /// No description provided for @goalCheckInNotifCountIt.
  ///
  /// In en, this message translates to:
  /// **'Count {value} for today'**
  String goalCheckInNotifCountIt(String value);

  /// No description provided for @goalCheckInNotifChoose.
  ///
  /// In en, this message translates to:
  /// **'Choose a smaller goal'**
  String get goalCheckInNotifChoose;

  /// No description provided for @goalCheckInSettingTitle.
  ///
  /// In en, this message translates to:
  /// **'Goal check-in'**
  String get goalCheckInSettingTitle;

  /// No description provided for @goalCheckInSettingDesc.
  ///
  /// In en, this message translates to:
  /// **'An evening nudge at 20:25 to lower today\'s goal when a habit is behind'**
  String get goalCheckInSettingDesc;

  /// Apple Watch app before the iPhone app sent any data
  ///
  /// In en, this message translates to:
  /// **'Open Habitt on your iPhone'**
  String get watchOpenOnIPhone;

  /// No description provided for @watchOpenOnIPhoneBody.
  ///
  /// In en, this message translates to:
  /// **'Your habits show up here once it syncs.'**
  String get watchOpenOnIPhoneBody;

  /// No description provided for @watchUpdateNeeded.
  ///
  /// In en, this message translates to:
  /// **'Update Habitt'**
  String get watchUpdateNeeded;

  /// No description provided for @watchUpdateNeededBody.
  ///
  /// In en, this message translates to:
  /// **'Update Habitt on your iPhone and Apple Watch to keep syncing.'**
  String get watchUpdateNeededBody;

  /// No description provided for @watchHealthNote.
  ///
  /// In en, this message translates to:
  /// **'Updates from Apple Health on your iPhone'**
  String get watchHealthNote;

  /// Apple Watch: tapping a habit that can only be logged on the phone (bedtime, wake time)
  ///
  /// In en, this message translates to:
  /// **'Log this one on your iPhone'**
  String get watchLogOnIPhone;

  /// No description provided for @watchShowHabits.
  ///
  /// In en, this message translates to:
  /// **'Show habits'**
  String get watchShowHabits;

  /// Apple Watch / Wear OS log screen, under the logged value inside the ring: '/10', '/10m' (the target has no unit). Keep it a bare slash, it must fit inside the ring
  ///
  /// In en, this message translates to:
  /// **'/{target}'**
  String watchOfTarget(String target);

  /// Apple Watch: accessibility label of a habit's check when not done
  ///
  /// In en, this message translates to:
  /// **'Complete {name}'**
  String watchCompleteHabit(String name);

  /// Apple Watch: accessibility label of a habit's check when done
  ///
  /// In en, this message translates to:
  /// **'Mark {name} as not done'**
  String watchUncompleteHabit(String name);

  /// No description provided for @watchLess.
  ///
  /// In en, this message translates to:
  /// **'Less'**
  String get watchLess;

  /// No description provided for @watchMore.
  ///
  /// In en, this message translates to:
  /// **'More'**
  String get watchMore;

  /// Wear OS app before the phone app sent any data
  ///
  /// In en, this message translates to:
  /// **'Open Habitt on your phone'**
  String get wearOpenOnPhone;

  /// No description provided for @wearHealthNote.
  ///
  /// In en, this message translates to:
  /// **'Updates from Health Connect on your phone'**
  String get wearHealthNote;

  /// Wear OS: tapping a habit that can only be logged on the phone (bedtime, wake time)
  ///
  /// In en, this message translates to:
  /// **'Log this one on your phone'**
  String get wearLogOnPhone;

  /// No description provided for @wearUpdateNeededBody.
  ///
  /// In en, this message translates to:
  /// **'Update Habitt on your phone and watch to keep syncing.'**
  String get wearUpdateNeededBody;

  /// Weekly check-in card button: raise the usual goal to the suggested value shown above it
  ///
  /// In en, this message translates to:
  /// **'Raise'**
  String get goalCheckInRaise;

  /// Weekly check-in card button: lower the usual goal to the suggested value shown above it
  ///
  /// In en, this message translates to:
  /// **'Lower'**
  String get goalCheckInLower;

  /// Weekly check-in card: label above the new goal once it was raised
  ///
  /// In en, this message translates to:
  /// **'Raised'**
  String get goalCheckInRaised;

  /// Weekly check-in card: label above the new goal once it was lowered
  ///
  /// In en, this message translates to:
  /// **'Lowered'**
  String get goalCheckInLowered;

  /// Lighter-day sheet: close without changing today's goal
  ///
  /// In en, this message translates to:
  /// **'Close'**
  String get lighterDayClose;

  /// Name of the sync feature, keep as is
  ///
  /// In en, this message translates to:
  /// **'Habitt Sync'**
  String get habittSyncTitle;

  /// Under the title of the Habitt Sync sheet, signed out
  ///
  /// In en, this message translates to:
  /// **'Keep your habits the same on all your devices. They are encrypted, and only your devices can read them.'**
  String get habittSyncDesc;

  /// Short line on the big Habitt Sync card, under the name
  ///
  /// In en, this message translates to:
  /// **'Real-time sync on all your devices'**
  String get habittSyncTagline;

  /// Small note on the Habitt Sync card: this option needs a Habitt account, Google Drive and iCloud don't
  ///
  /// In en, this message translates to:
  /// **'Account needed'**
  String get habittSyncAccountNeeded;

  /// Row and page title: the user's Habitt account
  ///
  /// In en, this message translates to:
  /// **'Account'**
  String get habittSyncAccount;

  /// Above the Google Drive and iCloud cards, under the Habitt Sync card
  ///
  /// In en, this message translates to:
  /// **'Or use your own cloud'**
  String get backupOwnCloud;

  /// Google Drive card. Drive is a name
  ///
  /// In en, this message translates to:
  /// **'Saved in your Drive'**
  String get backupSavedInDrive;

  /// iCloud card
  ///
  /// In en, this message translates to:
  /// **'Saved in your iCloud'**
  String get backupSavedInICloud;

  /// Small label on the Google Drive and iCloud cards: no Habitt account needed, only connect. Very short
  ///
  /// In en, this message translates to:
  /// **'Just connect'**
  String get backupJustConnect;

  /// Button: use the account already signed in for Google Drive backup
  ///
  /// In en, this message translates to:
  /// **'Continue as {email}'**
  String habittSyncContinueAs(String email);

  /// Title, button and link of the login page
  ///
  /// In en, this message translates to:
  /// **'Log in'**
  String get habittSyncLogIn;

  /// Title, button and link of the sign-up page
  ///
  /// In en, this message translates to:
  /// **'Sign up'**
  String get habittSyncSignUp;

  /// Login page, in front of the link habittSyncSignUp
  ///
  /// In en, this message translates to:
  /// **'Don\'t have an account?'**
  String get habittSyncNoAccount;

  /// Sign-up page, in front of the link habittSyncLogIn
  ///
  /// In en, this message translates to:
  /// **'Already have an account?'**
  String get habittSyncHaveAccount;

  /// Between the email form and the Google / Apple buttons
  ///
  /// In en, this message translates to:
  /// **'Or'**
  String get habittSyncOr;

  /// Button
  ///
  /// In en, this message translates to:
  /// **'Continue with Google'**
  String get habittSyncContinueWithGoogle;

  /// Button
  ///
  /// In en, this message translates to:
  /// **'Continue with Apple'**
  String get habittSyncContinueWithApple;

  /// Forgot password page, above the email field
  ///
  /// In en, this message translates to:
  /// **'We\'ll send you a link to the email address you signed up with.'**
  String get habittSyncForgotDesc;

  /// Dialog title after signing up: the link in the email has to be opened
  ///
  /// In en, this message translates to:
  /// **'Confirm your email'**
  String get habittSyncVerifyTitle;

  /// Text field hint
  ///
  /// In en, this message translates to:
  /// **'Password'**
  String get habittSyncPassword;

  /// Link, sends a password reset email
  ///
  /// In en, this message translates to:
  /// **'Forgot password?'**
  String get habittSyncForgotPassword;

  /// After Forgot password; must not reveal whether the account exists
  ///
  /// In en, this message translates to:
  /// **'If this email has an account, we sent it a link to reset the password.'**
  String get habittSyncResetSent;

  /// Dialog text under habittSyncVerifyTitle
  ///
  /// In en, this message translates to:
  /// **'We sent a link to {email}. Open it, then come back here.'**
  String habittSyncVerifyDesc(String email);

  /// Error when logging in with an email address that isn't confirmed yet
  ///
  /// In en, this message translates to:
  /// **'Not confirmed yet. Open the link in the email first.'**
  String get habittSyncVerifyNotYet;

  /// Button, signs out and goes back to the sign-in options
  ///
  /// In en, this message translates to:
  /// **'Use another account'**
  String get habittSyncUseOtherAccount;

  /// Button, starts the first setup
  ///
  /// In en, this message translates to:
  /// **'Set up'**
  String get habittSyncSetUp;

  /// The 28-character code that opens the synced data without another device. Menu row and sheet title
  ///
  /// In en, this message translates to:
  /// **'Recovery Code'**
  String get habittSyncRecoveryCode;

  /// Above the Recovery Code
  ///
  /// In en, this message translates to:
  /// **'Save this somewhere safe. If you lose your devices, it\'s the only way to get your synced habits back. We can\'t recover it for you.'**
  String get habittSyncRecoveryCodeDesc;

  /// Button, copies the Recovery Code
  ///
  /// In en, this message translates to:
  /// **'Copy'**
  String get habittSyncCopy;

  /// Confirmation popup after copying the Recovery Code
  ///
  /// In en, this message translates to:
  /// **'Copied'**
  String get habittSyncCopied;

  /// Checkbox that has to be ticked before setup continues
  ///
  /// In en, this message translates to:
  /// **'I saved my Recovery Code'**
  String get habittSyncSavedIt;

  /// Button
  ///
  /// In en, this message translates to:
  /// **'Continue'**
  String get habittSyncContinue;

  /// Button, replaces the Recovery Code
  ///
  /// In en, this message translates to:
  /// **'Make a new code'**
  String get habittSyncNewCode;

  /// Above a newly made Recovery Code that isn't active yet
  ///
  /// In en, this message translates to:
  /// **'This replaces your old Recovery Code, which stops working when you continue.'**
  String get habittSyncNewCodeDesc;

  /// Instead of the Recovery Code, when it was changed on another device
  ///
  /// In en, this message translates to:
  /// **'Your Recovery Code was changed on another device, so it can\'t be shown here.'**
  String get habittSyncCodeReplaced;

  /// Sheet title: this device is signed in but has no key yet
  ///
  /// In en, this message translates to:
  /// **'Unlock Habitt Sync'**
  String get habittSyncUnlockTitle;

  /// Instead of habittSyncUnlockDesc when sync was reset elsewhere
  ///
  /// In en, this message translates to:
  /// **'Habitt Sync was started over on another device. Link this device again.'**
  String get habittSyncKeysReplaced;

  /// Button
  ///
  /// In en, this message translates to:
  /// **'Use Recovery Code'**
  String get habittSyncUseRecoveryCode;

  /// Error: typed Recovery Code has a typo
  ///
  /// In en, this message translates to:
  /// **'That\'s not a valid Recovery Code. Check for typos.'**
  String get habittSyncRecoveryInvalid;

  /// Error: valid Recovery Code but not the current one of this account
  ///
  /// In en, this message translates to:
  /// **'This isn\'t the current Recovery Code of this account.'**
  String get habittSyncRecoveryWrong;

  /// Button under the two ways to unlock: no other device and no Recovery Code
  ///
  /// In en, this message translates to:
  /// **'I don\'t have either'**
  String get habittSyncHaveNeither;

  /// Dialog title and button: deletes the synced data
  ///
  /// In en, this message translates to:
  /// **'Start over'**
  String get habittSyncStartOver;

  /// Warning before deleting the synced data
  ///
  /// In en, this message translates to:
  /// **'Without another device or the Recovery Code, nobody can read the synced habits, not even us. Starting over deletes them from our servers for good. Habits on this device stay. Your other devices have to be linked again.'**
  String get habittSyncStartOverDesc;

  /// Button on a linked device and the sheet's title: adds a new device
  ///
  /// In en, this message translates to:
  /// **'Link another device'**
  String get habittSyncLinkAnother;

  /// New device, above the QR code. 'Link another device' is habittSyncLinkAnother
  ///
  /// In en, this message translates to:
  /// **'On a device that already uses Habitt Sync, open Backup & Sync, tap \"Link another device\" and scan this.'**
  String get habittSyncShowQrDesc;

  /// New device, above the 8-character code. 'Link another device' is habittSyncLinkAnother
  ///
  /// In en, this message translates to:
  /// **'On a device that already uses Habitt Sync, open Backup & Sync, tap \"Link another device\" and enter this code.'**
  String get habittSyncShowCodeDesc;

  /// Button: switch from the QR code to a short code
  ///
  /// In en, this message translates to:
  /// **'Use a code instead'**
  String get habittSyncUseCode;

  /// Button: switch from the short code to the QR code
  ///
  /// In en, this message translates to:
  /// **'Use a QR code instead'**
  String get habittSyncUseQr;

  /// Linked device, above the camera.
  ///
  /// In en, this message translates to:
  /// **'Log in to Habitt Sync on the new device, then scan the QR code it shows.'**
  String get habittSyncScanDesc;

  /// Linked device, above the field for the code. The quoted name is habittSyncUseCode
  ///
  /// In en, this message translates to:
  /// **'Log in to Habitt Sync on the new device and tap \"Use a code instead\". Enter that code here.'**
  String get habittSyncEnterCodeDesc;

  /// Text field hint: the 8-character code from the other device
  ///
  /// In en, this message translates to:
  /// **'Code'**
  String get habittSyncCode;

  /// In place of the camera view when it can't be used
  ///
  /// In en, this message translates to:
  /// **'The camera can\'t be used. Allow it in your device\'s settings, or use a code instead.'**
  String get habittSyncNoCamera;

  /// Both devices show a 6-digit number; a security check
  ///
  /// In en, this message translates to:
  /// **'Do both devices show this number?'**
  String get habittSyncCompareDesc;

  /// Answer to 'Do both devices show this number?'
  ///
  /// In en, this message translates to:
  /// **'Yes'**
  String get habittSyncYes;

  /// Answer to 'Do both devices show this number?'
  ///
  /// In en, this message translates to:
  /// **'No'**
  String get habittSyncNo;

  /// The number was confirmed here, waiting for the other device
  ///
  /// In en, this message translates to:
  /// **'Now confirm it on the other device.'**
  String get habittSyncConfirmOther;

  /// Confirmation popup after linking a device
  ///
  /// In en, this message translates to:
  /// **'Device linked'**
  String get habittSyncLinkedDone;

  /// Button
  ///
  /// In en, this message translates to:
  /// **'Try again'**
  String get habittSyncTryAgain;

  /// Linking failed: server unreachable or the device clock is wrong
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t connect. Check your internet, and that the date and time on this device are right.'**
  String get habittSyncPairConnection;

  /// Linking failed: the code is only valid for 5 minutes
  ///
  /// In en, this message translates to:
  /// **'The code expired.'**
  String get habittSyncPairExpired;

  /// Linking failed
  ///
  /// In en, this message translates to:
  /// **'Linking was stopped on the other device.'**
  String get habittSyncPairCancelled;

  /// Linking failed: scanned some unrelated QR code
  ///
  /// In en, this message translates to:
  /// **'That\'s not a Habitt Sync QR code.'**
  String get habittSyncPairInvalidQr;

  /// Linking failed
  ///
  /// In en, this message translates to:
  /// **'No device is waiting with this code. Check the code, and that both devices use the same account.'**
  String get habittSyncPairNotFound;

  /// Linking failed the security check
  ///
  /// In en, this message translates to:
  /// **'The devices didn\'t match, so nothing was shared. Try again.'**
  String get habittSyncPairTampered;

  /// Linking failed: sync was reset and the other device still has the old key
  ///
  /// In en, this message translates to:
  /// **'The other device needs to be linked again first. Use another device or your Recovery Code.'**
  String get habittSyncPairWrongKeys;

  /// Error
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t connect. Check your internet and try again.'**
  String get habittSyncErrorNetwork;

  /// Error
  ///
  /// In en, this message translates to:
  /// **'Something went wrong. Please try again.'**
  String get habittSyncErrorUnknown;

  /// Error
  ///
  /// In en, this message translates to:
  /// **'Wrong email or password.'**
  String get habittSyncErrorCredentials;

  /// Error
  ///
  /// In en, this message translates to:
  /// **'Enter a valid email address.'**
  String get habittSyncErrorInvalidEmail;

  /// Error when creating an account
  ///
  /// In en, this message translates to:
  /// **'This email already has an account. Sign in instead.'**
  String get habittSyncErrorEmailInUse;

  /// Error when choosing a password
  ///
  /// In en, this message translates to:
  /// **'Choose a longer password.'**
  String get habittSyncErrorWeakPassword;

  /// Error
  ///
  /// In en, this message translates to:
  /// **'Too many tries. Wait a few minutes and try again.'**
  String get habittSyncErrorTooMany;

  /// Error: account with this email was created with Google, Apple or a password
  ///
  /// In en, this message translates to:
  /// **'This email already has an account. Sign in the way you did before, and this one gets added to it.'**
  String get habittSyncErrorOtherMethod;

  /// Error when confirming with a different Google/Apple account
  ///
  /// In en, this message translates to:
  /// **'That\'s a different account. Use the one you\'re signed in with.'**
  String get habittSyncErrorWrongAccount;

  /// Two devices were set up at the same time
  ///
  /// In en, this message translates to:
  /// **'Habitt Sync was just set up on another device. Link this one to it.'**
  String get habittSyncErrorVaultExists;

  /// Button and dialog title
  ///
  /// In en, this message translates to:
  /// **'Disconnect Habitt Sync'**
  String get habittSyncDisconnect;

  /// Dialog before disconnecting this device
  ///
  /// In en, this message translates to:
  /// **'Habits on this device stay. To turn it on again here, you need another linked device or your Recovery Code.'**
  String get habittSyncDisconnectDesc;

  /// Dialog before deleting the account
  ///
  /// In en, this message translates to:
  /// **'Deletes your account and everything synced from our servers for good. Habits on this device stay.'**
  String get habittSyncDeleteDesc;

  /// Added to habittSyncDeleteDesc when Google Drive backup uses the same account
  ///
  /// In en, this message translates to:
  /// **'Google Drive backup gets disconnected too. The backup files in your Drive stay.'**
  String get habittSyncDeleteDescDrive;

  /// Added to the delete-account dialog when the user confirms with Google or Apple
  ///
  /// In en, this message translates to:
  /// **'You\'ll be asked to sign in once more to confirm.'**
  String get habittSyncSignInAgain;

  /// Dialog title, when this phone and the synced data differ
  ///
  /// In en, this message translates to:
  /// **'Which data do you want to keep?'**
  String get habittSyncKeepTitle;

  /// No description provided for @habittSyncKeepDesc.
  ///
  /// In en, this message translates to:
  /// **'This phone and Habitt Sync have different habits.'**
  String get habittSyncKeepDesc;

  /// No description provided for @habittSyncKeepBoth.
  ///
  /// In en, this message translates to:
  /// **'Keep both'**
  String get habittSyncKeepBoth;

  /// Under 'Keep both'
  ///
  /// In en, this message translates to:
  /// **'Merge habits and history'**
  String get habittSyncKeepBothDesc;

  /// Label of the phone the user is holding
  ///
  /// In en, this message translates to:
  /// **'This phone'**
  String get habittSyncThisPhone;

  /// No description provided for @habittSyncHabitCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 habit} other{{count} habits}}'**
  String habittSyncHabitCount(int count);

  /// habits is habittSyncHabitCount, when is one of the timeAgo texts or a date
  ///
  /// In en, this message translates to:
  /// **'{habits}, changed {when}'**
  String habittSyncHabitsChanged(String habits, String when);

  /// In the middle of a sentence or alone
  ///
  /// In en, this message translates to:
  /// **'just now'**
  String get timeAgoNow;

  /// No description provided for @timeAgoMinutes.
  ///
  /// In en, this message translates to:
  /// **'{count} min ago'**
  String timeAgoMinutes(int count);

  /// No description provided for @timeAgoHours.
  ///
  /// In en, this message translates to:
  /// **'{count} h ago'**
  String timeAgoHours(int count);

  /// In the middle of a sentence or alone
  ///
  /// In en, this message translates to:
  /// **'yesterday'**
  String get timeAgoYesterday;

  /// Status: all changes are synced
  ///
  /// In en, this message translates to:
  /// **'Everything is up to date'**
  String get habittSyncUpToDate;

  /// No description provided for @habittSyncNotSynced.
  ///
  /// In en, this message translates to:
  /// **'Not synced yet'**
  String get habittSyncNotSynced;

  /// Status and button: syncing waits until the user chose
  ///
  /// In en, this message translates to:
  /// **'Choose which data to keep'**
  String get habittSyncChooseData;

  /// No description provided for @habittSyncUnknownDevice.
  ///
  /// In en, this message translates to:
  /// **'Unknown device'**
  String get habittSyncUnknownDevice;

  /// Button: removes a device from the list
  ///
  /// In en, this message translates to:
  /// **'Remove'**
  String get habittSyncRemove;

  /// No description provided for @habittSyncRemoveTitle.
  ///
  /// In en, this message translates to:
  /// **'Remove {device}?'**
  String habittSyncRemoveTitle(String device);

  /// 'It' is the removed device
  ///
  /// In en, this message translates to:
  /// **'It stops syncing. The habits on it stay.'**
  String get habittSyncRemoveDesc;

  /// No description provided for @habittSyncRemovedNotice.
  ///
  /// In en, this message translates to:
  /// **'This device was removed from Habitt Sync'**
  String get habittSyncRemovedNotice;

  /// No description provided for @habittSyncOfferTitle.
  ///
  /// In en, this message translates to:
  /// **'Turn on Habitt Sync?'**
  String get habittSyncOfferTitle;

  /// No description provided for @habittSyncOfferDesc.
  ///
  /// In en, this message translates to:
  /// **'Your account has synced habits. Turn on Habitt Sync to get them on this device.'**
  String get habittSyncOfferDesc;

  /// Button and title: choose between Habitt Sync, Google Drive and iCloud
  ///
  /// In en, this message translates to:
  /// **'Switch sync option'**
  String get habittSyncSwitch;

  /// No description provided for @habittSyncSwitchDesc.
  ///
  /// In en, this message translates to:
  /// **'Only one can be on. Habitt Sync turns off on this device when you connect another one.'**
  String get habittSyncSwitchDesc;

  /// No description provided for @habittSyncSwitchTitle.
  ///
  /// In en, this message translates to:
  /// **'Switch to Habitt Sync?'**
  String get habittSyncSwitchTitle;

  /// cloud is 'Google Drive' or 'iCloud'
  ///
  /// In en, this message translates to:
  /// **'{cloud} sync turns off on this device. Your backups there stay.'**
  String habittSyncSwitchFrom(String cloud);

  /// Title of a list of backup files the app saved by itself
  ///
  /// In en, this message translates to:
  /// **'Automatic backups'**
  String get autoBackups;

  /// No description provided for @autoBackupsDesc.
  ///
  /// In en, this message translates to:
  /// **'Saved before Habitt Sync replaced habits on this device.'**
  String get autoBackupsDesc;

  /// Warning before importing a backup file
  ///
  /// In en, this message translates to:
  /// **'The habits on your other Habitt Sync devices get replaced too. If you don\'t want that, cancel and disconnect Habitt Sync first.'**
  String get habittSyncImportReplaces;

  /// No description provided for @soundPickerMore.
  ///
  /// In en, this message translates to:
  /// **'More sounds'**
  String get soundPickerMore;

  /// No description provided for @soundPickerHint.
  ///
  /// In en, this message translates to:
  /// **'Tap a sound to select and hear it. Tap again to replay.'**
  String get soundPickerHint;

  /// No description provided for @habittSyncEnded.
  ///
  /// In en, this message translates to:
  /// **'Paused. Real-time sync is now part of Habitt Plus.'**
  String get habittSyncEnded;

  /// No description provided for @supportAskTitle.
  ///
  /// In en, this message translates to:
  /// **'Enjoying Habitt?'**
  String get supportAskTitle;

  /// Page title: statistics that explain a user's habits. Keep it to one word
  ///
  /// In en, this message translates to:
  /// **'Insights'**
  String get insightsTitle;

  /// Line under the title Insights on the card that opens it
  ///
  /// In en, this message translates to:
  /// **'Connections, forecast and past recaps'**
  String get insightsHubText;

  /// Small tag: there is something the user hasn't seen
  ///
  /// In en, this message translates to:
  /// **'New'**
  String get insightsNew;

  /// Small tag with a lock on content that is part of Habitt Plus. Keep the name Plus
  ///
  /// In en, this message translates to:
  /// **'Plus'**
  String get insightsPlus;

  /// period is a month name like 'November' or a year like '2026', in its basic form; phrase the sentence so it needs no other case
  ///
  /// In en, this message translates to:
  /// **'Your {period} recap'**
  String insightsRecapTitle(String period);

  /// Recap: a summary of the month or year. period is a month name like 'November' or a year like '2026', in its basic form; phrase the sentence so it needs no other case
  ///
  /// In en, this message translates to:
  /// **'{period} recap'**
  String insightsRecapShort(String period);

  /// Page title
  ///
  /// In en, this message translates to:
  /// **'Monthly recap'**
  String get insightsMonthlyRecap;

  /// Page title
  ///
  /// In en, this message translates to:
  /// **'Yearly recap'**
  String get insightsYearlyRecap;

  /// No description provided for @insightsHabitOfMonth.
  ///
  /// In en, this message translates to:
  /// **'Habit of the month'**
  String get insightsHabitOfMonth;

  /// No description provided for @insightsHabitOfYear.
  ///
  /// In en, this message translates to:
  /// **'Habit of the year'**
  String get insightsHabitOfYear;

  /// No description provided for @insightsIsHabitOfMonth.
  ///
  /// In en, this message translates to:
  /// **'Habit of the month: {habit}'**
  String insightsIsHabitOfMonth(String habit);

  /// No description provided for @insightsIsHabitOfYear.
  ///
  /// In en, this message translates to:
  /// **'Habit of the year: {habit}'**
  String insightsIsHabitOfYear(String habit);

  /// No description provided for @insightsHabitsCompleted.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 habit completed} other{{count} habits completed}}'**
  String insightsHabitsCompleted(num count);

  /// Shown under the number, which is not part of the text
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{habit} other{habits}}'**
  String insightsHabitsUnit(int count);

  /// No description provided for @insightsDays.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 day} other{{count} days}}'**
  String insightsDays(int count);

  /// How often a habit was done
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 time} other{{count} times}}'**
  String insightsTimes(int count);

  /// total is never 1
  ///
  /// In en, this message translates to:
  /// **'{done} of {total} days'**
  String insightsDaysOf(int done, int total);

  /// How often a habit was done out of how often it was planned
  ///
  /// In en, this message translates to:
  /// **'{done} of {total} times'**
  String insightsTimesOf(int done, int total);

  /// Under a number, as in '7 of 30'
  ///
  /// In en, this message translates to:
  /// **'of {total}'**
  String insightsOfTotal(int total);

  /// A habit was done more often than in the period before. period is a month name like 'November' or a year like '2026', in its basic form; phrase the sentence so it needs no other case
  ///
  /// In en, this message translates to:
  /// **'Up from {count} in {period}'**
  String insightsUpFromCount(int count, String period);

  /// period is a month name like 'November' or a year like '2026', in its basic form; phrase the sentence so it needs no other case
  ///
  /// In en, this message translates to:
  /// **'Up from {percent}% in {period}'**
  String insightsUpFrom(int percent, String period);

  /// Neutral, no blame. period is a month name like 'November' or a year like '2026', in its basic form; phrase the sentence so it needs no other case
  ///
  /// In en, this message translates to:
  /// **'Down from {percent}% in {period}'**
  String insightsDownFrom(int percent, String period);

  /// period is a month name like 'November' or a year like '2026', in its basic form; phrase the sentence so it needs no other case
  ///
  /// In en, this message translates to:
  /// **'About the same as {period}'**
  String insightsSameAs(String period);

  /// Label above the habit completed most often
  ///
  /// In en, this message translates to:
  /// **'Most done'**
  String get insightsMostDone;

  /// Days on which every habit was completed
  ///
  /// In en, this message translates to:
  /// **'Perfect days'**
  String get insightsPerfectDays;

  /// Section title: share of planned habits that were completed
  ///
  /// In en, this message translates to:
  /// **'Completion'**
  String get insightsCompletion;

  /// period is a month name like 'November' or a year like '2026', in its basic form; phrase the sentence so it needs no other case
  ///
  /// In en, this message translates to:
  /// **'{period} was your best month'**
  String insightsBestMonth(String period);

  /// Section title
  ///
  /// In en, this message translates to:
  /// **'What changed'**
  String get insightsWhatChanged;

  /// Under the new value, as in '87% from 68%'
  ///
  /// In en, this message translates to:
  /// **'from {percent}%'**
  String insightsFromPercent(int percent);

  /// No description provided for @insightsAllSame.
  ///
  /// In en, this message translates to:
  /// **'Your habits stayed about the same'**
  String get insightsAllSame;

  /// Page title: two habits that tend to be completed on the same days
  ///
  /// In en, this message translates to:
  /// **'Connection'**
  String get insightsConnection;

  /// Section title: habits that tend to be completed on the same days
  ///
  /// In en, this message translates to:
  /// **'Connections'**
  String get insightsConnections;

  /// No description provided for @insightsConnectionNew.
  ///
  /// In en, this message translates to:
  /// **'New connection'**
  String get insightsConnectionNew;

  /// first and second are habit names like Walk or Read. Don't say that one causes the other
  ///
  /// In en, this message translates to:
  /// **'On days with {first}, you complete {second} more often'**
  String insightsMoreOften(String first, String second);

  /// first and second are habit names like Walk or Read. Don't say that one causes the other
  ///
  /// In en, this message translates to:
  /// **'On days with {first}, you complete {second} less often'**
  String insightsLessOften(String first, String second);

  /// Two habits are often completed on the same days
  ///
  /// In en, this message translates to:
  /// **'{first} and {second} go together'**
  String insightsGoTogether(String first, String second);

  /// On days the habit was done. Very short label
  ///
  /// In en, this message translates to:
  /// **'With {habit}'**
  String insightsWith(String habit);

  /// On days the habit was not done. Very short label
  ///
  /// In en, this message translates to:
  /// **'Without {habit}'**
  String insightsWithout(String habit);

  /// Section title
  ///
  /// In en, this message translates to:
  /// **'Month by month'**
  String get insightsMonthByMonth;

  /// Section title: the same connection seen from the other habit
  ///
  /// In en, this message translates to:
  /// **'The other way round'**
  String get insightsOtherWay;

  /// period is a range like 'June – November'
  ///
  /// In en, this message translates to:
  /// **'This shows what happens together, not why. It counts {count} days when both habits were planned ({period}).'**
  String insightsConnectionNote(int count, String period);

  /// Section title above a calendar of the month
  ///
  /// In en, this message translates to:
  /// **'Your days'**
  String get insightsYourDays;

  /// No description provided for @insightsYourYear.
  ///
  /// In en, this message translates to:
  /// **'Your year'**
  String get insightsYourYear;

  /// Logged: marked at least one habit as done
  ///
  /// In en, this message translates to:
  /// **'You logged something on {logged} of {total} days'**
  String insightsLoggedDays(int logged, int total);

  /// months is one month name or a list, in its basic form
  ///
  /// In en, this message translates to:
  /// **'Nothing logged in {months}, so it isn\'t counted against you'**
  String insightsUnusedMonths(String months);

  /// A month in which the app was barely used. Kind, no blame
  ///
  /// In en, this message translates to:
  /// **'A quiet month'**
  String get insightsQuietTitle;

  /// No description provided for @insightsQuietText.
  ///
  /// In en, this message translates to:
  /// **'You logged {logged} of {total} days. That\'s too few to compare, so here\'s just what you did.'**
  String insightsQuietText(int logged, int total);

  /// Under the name of a month in which the app wasn't used
  ///
  /// In en, this message translates to:
  /// **'Nothing logged'**
  String get insightsNothingLogged;

  /// No description provided for @insightsFirstRecap.
  ///
  /// In en, this message translates to:
  /// **'Your first recap comes on {date}'**
  String insightsFirstRecap(String date);

  /// period is a month name like 'November' or a year like '2026', in its basic form; phrase the sentence so it needs no other case
  ///
  /// In en, this message translates to:
  /// **'It sums up {period}: your habit of the month, longest streak, perfect days and more.'**
  String insightsFirstRecapText(String period);

  /// period is a month name like 'November' or a year like '2026', in its basic form; phrase the sentence so it needs no other case
  ///
  /// In en, this message translates to:
  /// **'No recap for {period}'**
  String insightsNoRecap(String period);

  /// No description provided for @insightsNoRecapText.
  ///
  /// In en, this message translates to:
  /// **'Nothing was logged, so there\'s nothing to sum up. The next one comes on {date}.'**
  String insightsNoRecapText(String date);

  /// No description provided for @insightsFindingTitle.
  ///
  /// In en, this message translates to:
  /// **'Finding out what goes together'**
  String get insightsFindingTitle;

  /// No description provided for @insightsFindingText.
  ///
  /// In en, this message translates to:
  /// **'After about 4 weeks of planned days, Habitt compares your habits with each other.'**
  String get insightsFindingText;

  /// date is a day such as January 1, always in the future
  ///
  /// In en, this message translates to:
  /// **'There are enough days now. Habitt compares your habits on {date}.'**
  String insightsComparedOn(String date);

  /// No description provided for @insightsWaitTitle.
  ///
  /// In en, this message translates to:
  /// **'Not enough days yet'**
  String get insightsWaitTitle;

  /// Both habits have to be planned on the same days
  ///
  /// In en, this message translates to:
  /// **'{habit} needs {count} planned days next to another habit.'**
  String insightsWaitText(String habit, int count);

  /// No description provided for @insightsNoneTitle.
  ///
  /// In en, this message translates to:
  /// **'No clear connections'**
  String get insightsNoneTitle;

  /// No description provided for @insightsNoneText.
  ///
  /// In en, this message translates to:
  /// **'Nothing stands out between your habits so far.'**
  String get insightsNoneText;

  /// No description provided for @insightsNoneHabitText.
  ///
  /// In en, this message translates to:
  /// **'Nothing stands out between {habit} and your other habits so far.'**
  String insightsNoneHabitText(String habit);

  /// Connections only work for habits planned on fixed days
  ///
  /// In en, this message translates to:
  /// **'Works with fixed days'**
  String get insightsFlexTitle;

  /// No description provided for @insightsFlexText.
  ///
  /// In en, this message translates to:
  /// **'{habit} can be done on any day, so its days can\'t be compared.'**
  String insightsFlexText(String habit);

  /// Section title
  ///
  /// In en, this message translates to:
  /// **'Forecast'**
  String get insightsForecast;

  /// No description provided for @insightsForecastBasis.
  ///
  /// In en, this message translates to:
  /// **'If you keep going like the last 8 weeks'**
  String get insightsForecastBasis;

  /// Title above what the paid version adds
  ///
  /// In en, this message translates to:
  /// **'See the whole picture'**
  String get insightsWholePicture;

  /// No description provided for @insightsFoundCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 connection found} other{{count} connections found}}'**
  String insightsFoundCount(int count);

  /// No description provided for @insightsFoundHabitText.
  ///
  /// In en, this message translates to:
  /// **'See what goes with {habit}.'**
  String insightsFoundHabitText(String habit);

  /// Button label (opens the page for buying Habitt Plus), keep it to one short verb
  ///
  /// In en, this message translates to:
  /// **'Unlock'**
  String get insightsUnlock;

  /// button label on the locked Insights sheet, keep it short
  ///
  /// In en, this message translates to:
  /// **'Unlock with Plus'**
  String get insightsUnlockPlus;

  /// No description provided for @insightsLockedSubtitle.
  ///
  /// In en, this message translates to:
  /// **'What’s behind these numbers, from your own habits'**
  String get insightsLockedSubtitle;

  /// No description provided for @insightsLockedRecaps.
  ///
  /// In en, this message translates to:
  /// **'Full recaps, month and year'**
  String get insightsLockedRecaps;

  /// No description provided for @insightsLockedMonthSubtitle.
  ///
  /// In en, this message translates to:
  /// **'The habits behind your month, not just the total'**
  String get insightsLockedMonthSubtitle;

  /// No description provided for @insightsLockedYearSubtitle.
  ///
  /// In en, this message translates to:
  /// **'The habits behind your year, not just the total'**
  String get insightsLockedYearSubtitle;

  /// No description provided for @insightsLockedChanges.
  ///
  /// In en, this message translates to:
  /// **'What went up or down'**
  String get insightsLockedChanges;

  /// No description provided for @insightsLockedTogether.
  ///
  /// In en, this message translates to:
  /// **'Habits that go together'**
  String get insightsLockedTogether;

  /// No description provided for @insightsLockedValue.
  ///
  /// In en, this message translates to:
  /// **'Hidden until you unlock Plus'**
  String get insightsLockedValue;

  /// No description provided for @insightsStaysFree.
  ///
  /// In en, this message translates to:
  /// **'Your calendar, streaks and charts stay free.'**
  String get insightsStaysFree;

  /// Title above what else the recap shows. period is a month name like 'November' or a year like '2026', in its basic form; phrase the sentence so it needs no other case
  ///
  /// In en, this message translates to:
  /// **'More from {period}'**
  String insightsMoreFrom(String period);

  /// No description provided for @insightsOfWhatPlanned.
  ///
  /// In en, this message translates to:
  /// **'{percent}% of what you planned'**
  String insightsOfWhatPlanned(int percent);

  /// Under a percentage: share of the planned habits
  ///
  /// In en, this message translates to:
  /// **'of planned'**
  String get insightsOfPlanned;

  /// How many habits or days were completed, very short. count is usually well above 1, so use the plural where the language has one
  ///
  /// In en, this message translates to:
  /// **'{count} done'**
  String insightsDoneCount(int count);

  /// Small text after a change such as '21 → 26 days': compared with that earlier period, as in 'vs. October' (not 'since October'). period is a month name like 'November' or a year like '2026', in its basic form; phrase it so it needs no other case
  ///
  /// In en, this message translates to:
  /// **'from {period}'**
  String insightsSince(String period);

  /// Button label next to a title, keep it very short
  ///
  /// In en, this message translates to:
  /// **'See all'**
  String get insightsSeeAll;

  /// Section title: how the current month is going. period is a month name like 'November', in its basic form; phrase it so it needs no other case
  ///
  /// In en, this message translates to:
  /// **'{period} so far'**
  String insightsSoFar(String period);

  /// Estimate for the end of this month, total is never 1
  ///
  /// In en, this message translates to:
  /// **'Heading for about {count} of {total} days'**
  String insightsHeadingFor(int count, int total);

  /// Days that will probably still be done this month. Short label
  ///
  /// In en, this message translates to:
  /// **'About {count} more'**
  String insightsAboutMore(int count);

  /// count is at least 7
  ///
  /// In en, this message translates to:
  /// **'{count}-day streak in sight'**
  String insightsStreakInSight(int count);

  /// Under the title: a streak of 14 days in sight. date is a day such as January 1
  ///
  /// In en, this message translates to:
  /// **'{habit} can get there on {date}'**
  String insightsStreakOn(String habit, String date);

  /// Welcome headline on first launch, three short lines separated by line breaks
  ///
  /// In en, this message translates to:
  /// **'No account.\nNo ads.\nYour habits stay on your phone.'**
  String get onboardingWelcomeTitle;

  /// No description provided for @onboardingWelcomeSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Backup is optional and encrypted.'**
  String get onboardingWelcomeSubtitle;

  /// No description provided for @onboardingPickTitle.
  ///
  /// In en, this message translates to:
  /// **'Pick your habits'**
  String get onboardingPickTitle;

  /// No description provided for @onboardingPickSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Start with two or three. You can add more any time.'**
  String get onboardingPickSubtitle;

  /// Button and dialog title: create your own habit
  ///
  /// In en, this message translates to:
  /// **'Add your own'**
  String get onboardingAddOwn;

  /// Heading above the habits the user created
  ///
  /// In en, this message translates to:
  /// **'Your own'**
  String get onboardingYourOwn;

  /// Heading above the popular habits
  ///
  /// In en, this message translates to:
  /// **'Popular'**
  String get onboardingPopular;

  /// No description provided for @onboardingSelectedCount.
  ///
  /// In en, this message translates to:
  /// **'{count} selected'**
  String onboardingSelectedCount(int count);

  /// Button label: skip setup and just look around
  ///
  /// In en, this message translates to:
  /// **'Just exploring'**
  String get onboardingJustExploring;

  /// No description provided for @onboardingSetupTitle.
  ///
  /// In en, this message translates to:
  /// **'Set them up'**
  String get onboardingSetupTitle;

  /// No description provided for @onboardingSetupSubtitle.
  ///
  /// In en, this message translates to:
  /// **'We filled these in. Tap anything to change it.'**
  String get onboardingSetupSubtitle;

  /// Tiny label above the daily target of a habit
  ///
  /// In en, this message translates to:
  /// **'Goal'**
  String get onboardingGoal;

  /// Tiny label above the time of day of a habit: clock time, NOT 'times' as in a count
  ///
  /// In en, this message translates to:
  /// **'Time'**
  String get onboardingTime;

  /// Tiny label and dialog title: how often a habit repeats
  ///
  /// In en, this message translates to:
  /// **'Repeat'**
  String get onboardingRepeat;

  /// Very short value in a narrow tile
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 day} other{{count} days}}'**
  String onboardingDaysCount(int count);

  /// source is Apple Health or Health Connect
  ///
  /// In en, this message translates to:
  /// **'Sync with {source}'**
  String onboardingSyncWith(String source);

  /// source is Apple Health or Health Connect
  ///
  /// In en, this message translates to:
  /// **'Fills in from {source} when you open Habitt.'**
  String onboardingHealthCaption(String source);

  /// No description provided for @onboardingDailyGoal.
  ///
  /// In en, this message translates to:
  /// **'Daily goal'**
  String get onboardingDailyGoal;

  /// Dialog title
  ///
  /// In en, this message translates to:
  /// **'Set time'**
  String get onboardingSetTime;

  /// Label above the Morning, Afternoon, Evening, Any time buttons
  ///
  /// In en, this message translates to:
  /// **'Or a part of the day'**
  String get onboardingPartOfDay;

  /// No description provided for @onboardingRemindTitle.
  ///
  /// In en, this message translates to:
  /// **'Want a reminder?'**
  String get onboardingRemindTitle;

  /// No description provided for @onboardingRemindSubtitle.
  ///
  /// In en, this message translates to:
  /// **'One per habit, at the time you set.'**
  String get onboardingRemindSubtitle;

  /// Button label, keep it to one short verb (turns reminders on)
  ///
  /// In en, this message translates to:
  /// **'Remind me'**
  String get onboardingRemindMe;

  /// No description provided for @onboardingDeniedTitle.
  ///
  /// In en, this message translates to:
  /// **'Notifications are off'**
  String get onboardingDeniedTitle;

  /// No description provided for @onboardingDeniedSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Your habits work without them.'**
  String get onboardingDeniedSubtitle;

  /// No description provided for @onboardingDeniedCardTitle.
  ///
  /// In en, this message translates to:
  /// **'Changed your mind?'**
  String get onboardingDeniedCardTitle;

  /// No description provided for @onboardingDeniedCardDesc.
  ///
  /// In en, this message translates to:
  /// **'Turn them on in your phone’s Settings. Habitt keeps the times you set.'**
  String get onboardingDeniedCardDesc;

  /// No description provided for @onboardingBreakTitle.
  ///
  /// In en, this message translates to:
  /// **'What usually breaks your streak?'**
  String get onboardingBreakTitle;

  /// No description provided for @onboardingBreakSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Pick all that apply and Habitt sets itself up for them.'**
  String get onboardingBreakSubtitle;

  /// No description provided for @onboardingBreakForgetting.
  ///
  /// In en, this message translates to:
  /// **'Forgetting'**
  String get onboardingBreakForgetting;

  /// No description provided for @onboardingBreakForgettingDesc.
  ///
  /// In en, this message translates to:
  /// **'It slips my mind'**
  String get onboardingBreakForgettingDesc;

  /// No description provided for @onboardingBreakNoPlan.
  ///
  /// In en, this message translates to:
  /// **'No plan for the day'**
  String get onboardingBreakNoPlan;

  /// No description provided for @onboardingBreakNoPlanDesc.
  ///
  /// In en, this message translates to:
  /// **'I don’t know when to fit it in'**
  String get onboardingBreakNoPlanDesc;

  /// No description provided for @onboardingBreakLowEnergy.
  ///
  /// In en, this message translates to:
  /// **'Low energy or a busy day'**
  String get onboardingBreakLowEnergy;

  /// No description provided for @onboardingBreakLowEnergyDesc.
  ///
  /// In en, this message translates to:
  /// **'The full goal feels too much'**
  String get onboardingBreakLowEnergyDesc;

  /// No description provided for @onboardingBreakMissed.
  ///
  /// In en, this message translates to:
  /// **'One missed day becomes a week'**
  String get onboardingBreakMissed;

  /// No description provided for @onboardingBreakMissedDesc.
  ///
  /// In en, this message translates to:
  /// **'Hard to start again'**
  String get onboardingBreakMissedDesc;

  /// Button label, keep it short
  ///
  /// In en, this message translates to:
  /// **'None of these'**
  String get onboardingNoneOfThese;

  /// No description provided for @onboardingAlarmTitle.
  ///
  /// In en, this message translates to:
  /// **'Ring until you act'**
  String get onboardingAlarmTitle;

  /// No description provided for @onboardingAlarmSubtitle.
  ///
  /// In en, this message translates to:
  /// **'An alarm keeps ringing until you dismiss it. Best for habits you can’t miss.'**
  String get onboardingAlarmSubtitle;

  /// No description provided for @onboardingAlarmSubtitleShort.
  ///
  /// In en, this message translates to:
  /// **'An alarm keeps ringing until you dismiss it.'**
  String get onboardingAlarmSubtitleShort;

  /// No description provided for @onboardingAlarmNeedsTitle.
  ///
  /// In en, this message translates to:
  /// **'Alarms need notifications'**
  String get onboardingAlarmNeedsTitle;

  /// No description provided for @onboardingAlarmNeedsDesc.
  ///
  /// In en, this message translates to:
  /// **'Allow them and pick which habits should ring.'**
  String get onboardingAlarmNeedsDesc;

  /// Button label, keep it to one short verb (allow notifications)
  ///
  /// In en, this message translates to:
  /// **'Allow'**
  String get onboardingAllow;

  /// Tiny label next to a switch that makes a habit ring like an alarm clock
  ///
  /// In en, this message translates to:
  /// **'Alarm'**
  String get onboardingAlarm;

  /// No description provided for @onboardingPlanTitle.
  ///
  /// In en, this message translates to:
  /// **'See your day as a plan'**
  String get onboardingPlanTitle;

  /// No description provided for @onboardingPlanSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Habits with a time line up from morning to night.'**
  String get onboardingPlanSubtitle;

  /// Button label, keep it short
  ///
  /// In en, this message translates to:
  /// **'Use plan view'**
  String get onboardingUsePlan;

  /// Button label, keep the list view instead of the plan view; keep it short
  ///
  /// In en, this message translates to:
  /// **'Keep list'**
  String get onboardingKeepList;

  /// No description provided for @onboardingLighterTitle.
  ///
  /// In en, this message translates to:
  /// **'A lighter goal for busy days'**
  String get onboardingLighterTitle;

  /// No description provided for @onboardingLighterSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Lower today’s goal and keep your streak. Your usual goal stays.'**
  String get onboardingLighterSubtitle;

  /// No description provided for @onboardingShorterStillCounts.
  ///
  /// In en, this message translates to:
  /// **'A shorter session still counts as completed.'**
  String get onboardingShorterStillCounts;

  /// No description provided for @onboardingMissedTitle.
  ///
  /// In en, this message translates to:
  /// **'Miss once, not twice'**
  String get onboardingMissedTitle;

  /// No description provided for @onboardingMissedSubtitle.
  ///
  /// In en, this message translates to:
  /// **'In the evening, Habitt offers a smaller goal for a habit you’re behind on.'**
  String get onboardingMissedSubtitle;

  /// No description provided for @onboardingMissedSubtitleInApp.
  ///
  /// In en, this message translates to:
  /// **'In the evening, open Habitt and it offers a smaller goal for a habit you’re behind on.'**
  String get onboardingMissedSubtitleInApp;

  /// About the evening check-in notification; time is a clock time like 20:25
  ///
  /// In en, this message translates to:
  /// **'At most one a day, at {time}.'**
  String onboardingOnePerDay(String time);

  /// No description provided for @onboardingFirstTitle.
  ///
  /// In en, this message translates to:
  /// **'Do the first one now'**
  String get onboardingFirstTitle;

  /// No description provided for @onboardingFirstSubtitle.
  ///
  /// In en, this message translates to:
  /// **'A glass of water, one page, anything you’ve already done today counts.'**
  String get onboardingFirstSubtitle;

  /// No description provided for @onboardingFirstHint.
  ///
  /// In en, this message translates to:
  /// **'Tap the circle to log it. Hold to complete it at once.'**
  String get onboardingFirstHint;

  /// Button label: nothing to log yet
  ///
  /// In en, this message translates to:
  /// **'Not yet'**
  String get onboardingNotYet;

  /// No description provided for @onboardingDoneTitle.
  ///
  /// In en, this message translates to:
  /// **'First one done!'**
  String get onboardingDoneTitle;

  /// No description provided for @onboardingDoneDesc.
  ///
  /// In en, this message translates to:
  /// **'Day {streak} of your {habit} streak.'**
  String onboardingDoneDesc(int streak, String habit);

  /// Button label: enter the app
  ///
  /// In en, this message translates to:
  /// **'Start'**
  String get onboardingStart;

  /// Button label: verb, record progress (not a log file)
  ///
  /// In en, this message translates to:
  /// **'Log'**
  String get log;

  /// No description provided for @logHowMuchToday.
  ///
  /// In en, this message translates to:
  /// **'How much so far today?'**
  String get logHowMuchToday;

  /// Shown when logging progress for a past or other day
  ///
  /// In en, this message translates to:
  /// **'How much that day?'**
  String get logHowMuchThatDay;

  /// Under a big number: "6" then "of 10 dl". target is the amount with its unit
  ///
  /// In en, this message translates to:
  /// **'of {target}'**
  String logOfTarget(String target);

  /// Paywall title, followed by a badge with the word Plus
  ///
  /// In en, this message translates to:
  /// **'Upgrade to'**
  String get plusUpgradeTo;

  /// No description provided for @plusTagline.
  ///
  /// In en, this message translates to:
  /// **'Build stronger habits with more control'**
  String get plusTagline;

  /// Paywall subtitle at the end of onboarding
  ///
  /// In en, this message translates to:
  /// **'Habitt is free to use. Plus gives you more:'**
  String get plusOnboardingDesc;

  /// Why real-time sync stopped, on the paywall and in a dialog
  ///
  /// In en, this message translates to:
  /// **'Real-time sync costs money to run, so it is now part of Habitt Plus. Your habits stay on this device, and your synced data is kept for at least 30 days.'**
  String get plusSyncEndedDesc;

  /// No description provided for @plusBenefitSync.
  ///
  /// In en, this message translates to:
  /// **'Real-time sync on all your devices'**
  String get plusBenefitSync;

  /// No description provided for @plusBenefitInsights.
  ///
  /// In en, this message translates to:
  /// **'Advanced stats and insights'**
  String get plusBenefitInsights;

  /// Small badge on the yearly plan, compared with paying monthly for a year
  ///
  /// In en, this message translates to:
  /// **'Save {percent}%'**
  String plusSave(int percent);

  /// On a plan card: length of the free trial
  ///
  /// In en, this message translates to:
  /// **'{days, plural, =1{1 day free} other{{days} days free}}'**
  String plusTrialDays(int days);

  /// Under the plans. trial is "7 days free", price has its currency
  ///
  /// In en, this message translates to:
  /// **'{trial}, then {price} per year. Cancel anytime.'**
  String plusTermsTrialYearly(String trial, String price);

  /// Under the plans. trial is "7 days free", price has its currency
  ///
  /// In en, this message translates to:
  /// **'{trial}, then {price} per month. Cancel anytime.'**
  String plusTermsTrialMonthly(String trial, String price);

  /// No description provided for @plusTermsYearly.
  ///
  /// In en, this message translates to:
  /// **'{price} per year. Cancel anytime.'**
  String plusTermsYearly(String price);

  /// No description provided for @plusTermsMonthly.
  ///
  /// In en, this message translates to:
  /// **'{price} per month. Cancel anytime.'**
  String plusTermsMonthly(String price);

  /// No description provided for @plusTermsLifetime.
  ///
  /// In en, this message translates to:
  /// **'Pay once, keep it forever.'**
  String get plusTermsLifetime;

  /// Button label: start the free trial of the selected plan
  ///
  /// In en, this message translates to:
  /// **'Try for free'**
  String get plusTry;

  /// Button label: buy the selected subscription
  ///
  /// In en, this message translates to:
  /// **'Subscribe'**
  String get plusSubscribe;

  /// Button label: buy the one-time plan
  ///
  /// In en, this message translates to:
  /// **'Buy'**
  String get plusBuy;

  /// Link on the paywall for people who subscribed on another device
  ///
  /// In en, this message translates to:
  /// **'Already subscribed? Log in'**
  String get plusLogIn;

  /// After Restore purchases or logging in found nothing
  ///
  /// In en, this message translates to:
  /// **'No Habitt Plus purchase was found.'**
  String get plusNotFound;

  /// No description provided for @plusFailed.
  ///
  /// In en, this message translates to:
  /// **'That didn’t work. Please try again.'**
  String get plusFailed;

  /// No description provided for @plusPending.
  ///
  /// In en, this message translates to:
  /// **'Your payment is still being processed. Plus unlocks as soon as it goes through.'**
  String get plusPending;

  /// Toast after buying
  ///
  /// In en, this message translates to:
  /// **'Welcome to Habitt Plus'**
  String get plusWelcome;

  /// Title of the card that opens the paywall, and a button label
  ///
  /// In en, this message translates to:
  /// **'Get Habitt Plus'**
  String get plusGet;

  /// No description provided for @plusCardDesc.
  ///
  /// In en, this message translates to:
  /// **'Enjoy all the benefits of the app'**
  String get plusCardDesc;

  /// Under "Habitt Plus" on the profile when the user has it
  ///
  /// In en, this message translates to:
  /// **'Everything is unlocked. Thank you!'**
  String get plusActiveDesc;

  /// Subscription was cancelled and runs out on this date
  ///
  /// In en, this message translates to:
  /// **'Ends {date}'**
  String plusEndsOn(String date);

  /// On computers, where Habitt Plus cannot be bought
  ///
  /// In en, this message translates to:
  /// **'Subscribe in Habitt on your iPhone or Android phone with the same account, and sync continues here.'**
  String get plusOnPhone;

  /// Like plusSyncEndedDesc, once the day the synced data is deleted is known
  ///
  /// In en, this message translates to:
  /// **'Real-time sync costs money to run, so it is now part of Habitt Plus. Your habits stay on this device, but your synced data is deleted from our servers on {date}.'**
  String plusSyncEndedDescDate(String date);

  /// Notice for people who sync without Habitt Plus, shown once
  ///
  /// In en, this message translates to:
  /// **'Real-time sync costs money to run, so it becomes part of Habitt Plus on {date}. Until then it keeps working as before. Your habits always stay on this device.'**
  String plusSyncFreeUntilDesc(String date);

  /// Short line on the Habitt Sync card, the last day of syncing without Habitt Plus
  ///
  /// In en, this message translates to:
  /// **'Free until {date}'**
  String habittSyncFreeUntil(String date);

  /// Title: how to get Habitt Plus on the user's other devices. Short
  ///
  /// In en, this message translates to:
  /// **'Use Plus on all devices'**
  String get plusDevicesTitle;

  /// Under plusDevicesTitle
  ///
  /// In en, this message translates to:
  /// **'Log in with the same account on each one.'**
  String get plusDevicesDesc;

  /// After logging in on the paywall, when the account has no purchase
  ///
  /// In en, this message translates to:
  /// **'No Habitt Plus on this account. Log in with this account on the phone you bought it on.'**
  String get plusNotFoundAccount;

  /// Button label on the profile page while logged out. Short
  ///
  /// In en, this message translates to:
  /// **'Create account'**
  String get createAccount;

  /// Last sentence before logging out
  ///
  /// In en, this message translates to:
  /// **'Your habits, name and photo stay on this device.'**
  String get logOutKeeps;

  /// Warning before logging out while Habitt Sync is on
  ///
  /// In en, this message translates to:
  /// **'Habitt Sync stops on this device. To turn it on again here, you need another linked device or your Recovery Code.'**
  String get logOutStopsHabittSync;

  /// Warning before logging out while Google Drive backup is on
  ///
  /// In en, this message translates to:
  /// **'Google Drive backup stops too. The backups in your Drive stay.'**
  String get logOutStopsDrive;

  /// No description provided for @logOutStopsPlus.
  ///
  /// In en, this message translates to:
  /// **'Habitt Plus turns off on this device. Log in again or restore your purchase to get it back.'**
  String get logOutStopsPlus;

  /// Title of a question right after logging out or deleting the account
  ///
  /// In en, this message translates to:
  /// **'iCloud sync is still on'**
  String get iCloudStillOnTitle;

  /// Under iCloudStillOnTitle
  ///
  /// In en, this message translates to:
  /// **'iCloud doesn\'t use your Habitt account, so your habits, name and photo keep syncing between your Apple devices. Turn it off on this device too? Your habits and the backups in iCloud stay.'**
  String get iCloudStillOnDesc;

  /// Button label: leave iCloud sync on. A half-width button: one word where possible, at most 11 characters
  ///
  /// In en, this message translates to:
  /// **'Keep on'**
  String get keepOn;

  /// Button label: turn iCloud sync off. Short, a half-width button
  ///
  /// In en, this message translates to:
  /// **'Turn off'**
  String get turnOff;

  /// Title of a dialog after connecting Google Drive, which also logged the user in
  ///
  /// In en, this message translates to:
  /// **'You\'re now logged in'**
  String get nowLoggedInTitle;

  /// Under nowLoggedInTitle. {email} is an email address
  ///
  /// In en, this message translates to:
  /// **'Google Drive is connected, and you\'re logged in to Habitt as {email}. To log out, open your profile.'**
  String nowLoggedInDesc(String email);

  /// Added when turning off Google Drive, iCloud or Habitt Sync
  ///
  /// In en, this message translates to:
  /// **'You stay logged in.'**
  String get staysLoggedIn;

  /// Question before disconnecting Google Drive
  ///
  /// In en, this message translates to:
  /// **'Backup to Google Drive stops on this device. Your habits here and the backups in your Drive stay.'**
  String get disconnectDriveDesc;

  /// Question before disconnecting iCloud
  ///
  /// In en, this message translates to:
  /// **'iCloud sync stops on this device. Your habits here and the backups in iCloud stay.'**
  String get disconnectICloudDesc;

  /// Button label. Short, a half-width button
  ///
  /// In en, this message translates to:
  /// **'Disconnect'**
  String get disconnect;

  /// Which Google account the Google Drive backup uses. {email} is an email address
  ///
  /// In en, this message translates to:
  /// **'Connected to {email}'**
  String driveConnectedAs(String email);

  /// Short notice when the user removed Habitt's access in their Google account
  ///
  /// In en, this message translates to:
  /// **'Habitt can\'t access your Google Drive any more. Connect it again to back up.'**
  String get driveAccessRevoked;

  /// Error after choosing a profile photo
  ///
  /// In en, this message translates to:
  /// **'This photo can\'t be used. Try another one.'**
  String get photoUnreadable;

  /// Reminder text for a habit on the day after it was missed
  ///
  /// In en, this message translates to:
  /// **'You missed it yesterday. Today is a good day to come back.'**
  String get missNudgeYesterday;

  /// Reminder text for a habit whose last planned day was missed, but that day wasn't yesterday
  ///
  /// In en, this message translates to:
  /// **'You missed it last time. Today is a good day to come back.'**
  String get missNudgeLastTime;

  /// Notification later in the day for a habit that was missed yesterday
  ///
  /// In en, this message translates to:
  /// **'You missed it yesterday. There is still time today.'**
  String get missNudgeYesterdayOwn;

  /// Notification later in the day for a habit whose last planned day was missed, but that day wasn't yesterday
  ///
  /// In en, this message translates to:
  /// **'You missed it last time. There is still time today.'**
  String get missNudgeLastTimeOwn;

  /// Title of a switch: a reminder on the next planned day after a habit was missed
  ///
  /// In en, this message translates to:
  /// **'Remind me after a miss'**
  String get missNudgeTitle;

  /// Explains why the reminder after a miss is offered. A break is planned days missed in a row
  ///
  /// In en, this message translates to:
  /// **'{long} of {total, plural, =1{1 break} other{{total} breaks}} lasted 3 days or more'**
  String missNudgeBreaks(int long, int total);

  /// Description of the notification setting "Remind me after a miss"
  ///
  /// In en, this message translates to:
  /// **'On the next planned day, for the habits you turned it on for in Insights'**
  String get missNudgeSettingDesc;

  /// Section title: the one thing to work on this week
  ///
  /// In en, this message translates to:
  /// **'This week'**
  String get focusThisWeek;

  /// Section title: the habit the user picked to work on for two weeks
  ///
  /// In en, this message translates to:
  /// **'Your focus'**
  String get focusYours;

  /// Suggestion to give a habit extra attention for two weeks
  ///
  /// In en, this message translates to:
  /// **'Focus on {habit}'**
  String focusOn(String habit);

  /// Why a habit is suggested. Must not say or imply that one causes the other.
  ///
  /// In en, this message translates to:
  /// **'Your better days go with it, and it still has room to grow: you did it on {done} of the last {total} days.'**
  String focusReasonDriver(int done, int total);

  /// Why a habit is suggested
  ///
  /// In en, this message translates to:
  /// **'You did it on {done} of the last {total} days, less often than in the 4 weeks before.'**
  String focusReasonSlipping(int done, int total);

  /// Button label: pick this habit as the focus. Short, a half-width button
  ///
  /// In en, this message translates to:
  /// **'Focus'**
  String get focusStart;

  /// Button label: end the focus early. Short
  ///
  /// In en, this message translates to:
  /// **'Stop'**
  String get focusStop;

  /// How far the two weeks are
  ///
  /// In en, this message translates to:
  /// **'Day {day} of {total}'**
  String focusDayOf(int day, int total);

  /// Legend: a day on which the habit was done
  ///
  /// In en, this message translates to:
  /// **'Done'**
  String get focusDayDone;

  /// Legend: a day on which the habit was started but not finished
  ///
  /// In en, this message translates to:
  /// **'Partly done'**
  String get focusDayPartly;

  /// Legend: a day on which the habit was missed
  ///
  /// In en, this message translates to:
  /// **'Missed'**
  String get focusDayMissed;

  /// All other habits together
  ///
  /// In en, this message translates to:
  /// **'Everything else'**
  String get focusEverythingElse;

  /// {date} is a day such as 21 December
  ///
  /// In en, this message translates to:
  /// **'Your result comes on {date}.'**
  String focusResultComes(String date);

  /// Good news, no advice this week
  ///
  /// In en, this message translates to:
  /// **'Nothing needs work this week'**
  String get focusCalmTitle;

  /// Good news, no advice this week
  ///
  /// In en, this message translates to:
  /// **'Your habits are steady. Keep going like this.'**
  String get focusCalmText;

  /// For new users, before there is enough data for advice
  ///
  /// In en, this message translates to:
  /// **'Your first idea is on its way'**
  String get focusFirstTitle;

  /// For new users, before there is enough data for advice
  ///
  /// In en, this message translates to:
  /// **'Habitt first needs to see what your weeks usually look like.'**
  String get focusFirstText;

  /// Section title: habits that go well
  ///
  /// In en, this message translates to:
  /// **'Going well'**
  String get trendsGoingWell;

  /// Section title: habits done clearly less often than before. Kind, not blaming
  ///
  /// In en, this message translates to:
  /// **'Slipping'**
  String get trendsSlipping;

  /// No habit is done clearly less often than before
  ///
  /// In en, this message translates to:
  /// **'Nothing is slipping right now'**
  String get trendsNothingSlips;

  /// Period of the numbers below
  ///
  /// In en, this message translates to:
  /// **'Last 4 weeks'**
  String get trendsLastWeeks;

  /// Completion rose
  ///
  /// In en, this message translates to:
  /// **'Up from {percent}% the 4 weeks before'**
  String trendsUpFrom(int percent);

  /// Completion fell
  ///
  /// In en, this message translates to:
  /// **'Down from {percent}% the 4 weeks before'**
  String trendsDownFrom(int percent);

  /// How many of the planned days a habit was done on
  ///
  /// In en, this message translates to:
  /// **'On {done} of {total} days'**
  String trendsOnDays(int done, int total);

  /// For new users
  ///
  /// In en, this message translates to:
  /// **'Comparing your weeks'**
  String get trendsWaitTitle;

  /// For new users, above a progress bar
  ///
  /// In en, this message translates to:
  /// **'Your last 4 weeks are compared with the 4 before.'**
  String get trendsWaitText;

  /// The app was hardly used lately. No blame
  ///
  /// In en, this message translates to:
  /// **'Too few days to compare'**
  String get trendsFewTitle;

  /// The app was hardly used lately. No blame
  ///
  /// In en, this message translates to:
  /// **'Your weeks are compared again once you\'ve logged something on about 10 days.'**
  String get trendsFewText;

  /// Section title: a weekday on which a habit is done clearly less often
  ///
  /// In en, this message translates to:
  /// **'{day, select, mon{Your Mondays} tue{Your Tuesdays} wed{Your Wednesdays} thu{Your Thursdays} fri{Your Fridays} sat{Your Saturdays} weekend{Your weekends} other{Your Sundays}}'**
  String weekdayTitle(String day);

  /// How often a habit is done on a weekday. {percent} and {others} are numbers with a percent sign
  ///
  /// In en, this message translates to:
  /// **'You do it on {percent} of {day, select, mon{Mondays} tue{Tuesdays} wed{Wednesdays} thu{Thursdays} fri{Fridays} sat{Saturdays} weekend{weekend days} other{Sundays}} and {others} of other days.'**
  String weekdaySentence(String percent, String others, String day);

  /// {month} is the name of a month
  ///
  /// In en, this message translates to:
  /// **'Since {month}'**
  String weekdaySince(String month);

  /// Title of a question: stop planning the habit on this weekday
  ///
  /// In en, this message translates to:
  /// **'{day, select, mon{Take Mondays off?} tue{Take Tuesdays off?} wed{Take Wednesdays off?} thu{Take Thursdays off?} fri{Take Fridays off?} sat{Take Saturdays off?} weekend{Take weekends off?} other{Take Sundays off?}}'**
  String weekdayOffTitle(String day);

  /// What happens after confirming
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{{habit} will be planned on 1 day a week from now on.} other{{habit} will be planned on {count} days a week from now on.}}'**
  String weekdayOffText(String habit, int count);

  /// Shown after a weekday was taken off, next to an Undo button
  ///
  /// In en, this message translates to:
  /// **'{day, select, mon{Mondays are off now} tue{Tuesdays are off now} wed{Wednesdays are off now} thu{Thursdays are off now} fri{Fridays are off now} sat{Saturdays are off now} weekend{Weekends are off now} other{Sundays are off now}}'**
  String weekdayOffDone(String day);

  /// Title of a locked section: which weekdays are harder
  ///
  /// In en, this message translates to:
  /// **'Your weekdays'**
  String get weekdaysYours;

  /// Section title: the habit that goes with clearly better days. Must not say or imply that one causes the other.
  ///
  /// In en, this message translates to:
  /// **'What drives your days'**
  String get driverTitle;

  /// On days with this habit the others are done more often too. Must not say or imply that one causes the other.
  ///
  /// In en, this message translates to:
  /// **'Better days go with {habit}'**
  String driverGoesWith(String habit);

  /// About the habit named above. Must not say or imply that one causes the other.
  ///
  /// In en, this message translates to:
  /// **'On days with it, you finish about twice as much of everything else.'**
  String get driverTwice;

  /// About the habit named above. Both are numbers with a percent sign. Must not say or imply that one causes the other.
  ///
  /// In en, this message translates to:
  /// **'On days with it, you finish {percent} of everything else, and {others} on days without.'**
  String driverMore(String percent, String others);

  /// Label of a bar: days without the habit named above
  ///
  /// In en, this message translates to:
  /// **'Without'**
  String get driverWithout;

  /// Button label
  ///
  /// In en, this message translates to:
  /// **'Make it my focus'**
  String get driverFocus;

  /// For new users
  ///
  /// In en, this message translates to:
  /// **'Looking for what goes together'**
  String get driverWaitTitle;

  /// For new users
  ///
  /// In en, this message translates to:
  /// **'This takes at least 15 days with a habit and 15 without. Not everyone has a habit that stands out.'**
  String get driverWaitText;

  /// Under a progress bar
  ///
  /// In en, this message translates to:
  /// **'{count} of at least {total} days'**
  String driverWaitDays(int count, int total);

  /// Section title: monthly and yearly recaps
  ///
  /// In en, this message translates to:
  /// **'Recaps'**
  String get insightsRecaps;

  /// The two weeks of the focus are over
  ///
  /// In en, this message translates to:
  /// **'Your two weeks are up'**
  String get focusUp;

  /// Card that opens the result of a focus
  ///
  /// In en, this message translates to:
  /// **'See what changed with {habit}'**
  String focusSeeResult(String habit);

  /// Card with the suggestion of a habit to focus on
  ///
  /// In en, this message translates to:
  /// **'One idea for this week'**
  String get focusIdea;

  /// Title of the page with the result of a focus
  ///
  /// In en, this message translates to:
  /// **'Your two weeks'**
  String get focusResultTitle;

  /// Result: the habit and all others were done more often. Names no cause
  ///
  /// In en, this message translates to:
  /// **'{habit} moved up, and so did the rest'**
  String focusBothUp(String habit);

  /// Result: the habit was done more often
  ///
  /// In en, this message translates to:
  /// **'{habit} moved up'**
  String focusHabitUp(String habit);

  /// Result: the habit was done more often, all others less. Names no cause
  ///
  /// In en, this message translates to:
  /// **'{habit} moved up, the rest fell'**
  String focusHabitUpRestDown(String habit);

  /// Result: the habit was done about as often as before, all others more. Names no cause
  ///
  /// In en, this message translates to:
  /// **'{habit} stayed the same, the rest moved up'**
  String focusRestUp(String habit);

  /// Result: the habit was done about as often as before, all others less. Names no cause
  ///
  /// In en, this message translates to:
  /// **'{habit} stayed the same, the rest fell'**
  String focusRestDown(String habit);

  /// Result, neutral, no blame
  ///
  /// In en, this message translates to:
  /// **'{habit} was done less often'**
  String focusHabitDown(String habit);

  /// Result: nothing changed much
  ///
  /// In en, this message translates to:
  /// **'About the same as before'**
  String get focusSame;

  /// Result: nothing got better
  ///
  /// In en, this message translates to:
  /// **'That is worth knowing too. Something else may suit you better right now.'**
  String get focusSameText;

  /// Result without a comparison, because there was too little data before
  ///
  /// In en, this message translates to:
  /// **'{habit}, two weeks on'**
  String focusNoCompare(String habit);

  /// Result: the app was hardly used in the two weeks. No blame
  ///
  /// In en, this message translates to:
  /// **'Too few days to compare'**
  String get focusFew;

  /// Result: the app was hardly used in the two weeks. No blame
  ///
  /// In en, this message translates to:
  /// **'You logged something on {logged} of 14 days.'**
  String focusFewText(int logged);

  /// Unit after a number, which can be a half such as 4.5
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{day a week} other{days a week}}'**
  String focusDaysAWeek(num count);

  /// After a percentage: that much of all other habits was completed
  ///
  /// In en, this message translates to:
  /// **'completed'**
  String get focusCompleted;

  /// Section title
  ///
  /// In en, this message translates to:
  /// **'Your 14 days'**
  String get focusYourDays;

  /// How often the habit was done in the two weeks
  ///
  /// In en, this message translates to:
  /// **'Done on {done} of {total} days'**
  String focusDoneOn(int done, int total);

  /// Button label: closes a good result
  ///
  /// In en, this message translates to:
  /// **'Great'**
  String get focusGreat;

  /// Button label: closes a neutral result
  ///
  /// In en, this message translates to:
  /// **'Got it'**
  String get focusGotIt;

  /// Footnote
  ///
  /// In en, this message translates to:
  /// **'Compared with the 4 weeks before.'**
  String get focusCompared;

  /// Footnote: the focus isn't said to be the cause
  ///
  /// In en, this message translates to:
  /// **'Compared with the 4 weeks before. Other things may have changed in these two weeks too.'**
  String get focusComparedOther;

  /// Section title: results of earlier focuses
  ///
  /// In en, this message translates to:
  /// **'Past results'**
  String get focusPast;

  /// Section title: totals such as 1,032 push-ups in the month
  ///
  /// In en, this message translates to:
  /// **'What it adds up to'**
  String get recapAddsUp;

  /// A total in the period before, for example 860 in October
  ///
  /// In en, this message translates to:
  /// **'{amount} in {period}'**
  String recapCountIn(String amount, String period);

  /// The habit with the longest streak, which hasn't ended
  ///
  /// In en, this message translates to:
  /// **'{habit}, still going'**
  String recapStillGoing(String habit);

  /// What Habitt Plus adds. At most two short lines
  ///
  /// In en, this message translates to:
  /// **'One thing to work on each week'**
  String get lockedFocus;

  /// What Habitt Plus adds. At most two short lines
  ///
  /// In en, this message translates to:
  /// **'What goes well and what slips'**
  String get lockedTrends;

  /// Read out after the new value, for example Before: 4
  ///
  /// In en, this message translates to:
  /// **'Before: {value}'**
  String focusBeforeValue(String value);

  /// Title above the habits that are done more often on days with one habit
  ///
  /// In en, this message translates to:
  /// **'Goes better with it'**
  String get driverBetterWith;

  /// Below the title Goes better with it. Never say that the habit is the cause
  ///
  /// In en, this message translates to:
  /// **'Habits done clearly more often on days with {habit}'**
  String driverBetterCaption(String habit);

  /// Legend for pale dots: days on which it is done with or without the other habit. Short
  ///
  /// In en, this message translates to:
  /// **'Done either way'**
  String get driverEitherWay;

  /// Legend for bright dots: the days that come on top with the habit. Short
  ///
  /// In en, this message translates to:
  /// **'More with {habit}'**
  String driverMoreWith(String habit);

  /// How often a habit is done on days with another one, out of 10. Short
  ///
  /// In en, this message translates to:
  /// **'{done} of 10 days'**
  String driverOfTen(int done);

  /// Below 9 of 10 days: how many of 10 days without the other habit. Short
  ///
  /// In en, this message translates to:
  /// **'{done} without'**
  String driverOfTenWithout(int done);

  /// count is at least 3. Never say that the habit is the cause
  ///
  /// In en, this message translates to:
  /// **'{count, plural, other{{count} habits are done more often on days with it}}'**
  String driverCardHabits(int count);

  /// button label: opens the list of other habits to focus on
  ///
  /// In en, this message translates to:
  /// **'Other ideas'**
  String get focusOther;

  /// Below the title Other ideas
  ///
  /// In en, this message translates to:
  /// **'Pick the one you want to give two weeks.'**
  String get focusOtherCaption;

  /// Why a habit is worth a focus
  ///
  /// In en, this message translates to:
  /// **'You did it on {done} of the last {total} days.'**
  String focusReasonLow(int done, int total);

  /// Title above suggestions to raise or lower a goal
  ///
  /// In en, this message translates to:
  /// **'Goals to adjust'**
  String get goalsTitle;

  /// Below a disabled button: another habit is the focus until that date
  ///
  /// In en, this message translates to:
  /// **'{habit} is your focus until {date}.'**
  String focusUntil(String habit, String date);

  /// On a habit's page, when that habit is the running focus of two weeks
  ///
  /// In en, this message translates to:
  /// **'This is your focus, day {day} of {total}.'**
  String focusIsThis(int day, int total);

  /// Below the habit that goes with better days, as this week's idea
  ///
  /// In en, this message translates to:
  /// **'Your better days go with it.'**
  String get focusDriverShort;

  /// Title above how a running focus of two weeks goes
  ///
  /// In en, this message translates to:
  /// **'So far'**
  String get focusSoFar;

  /// Label of a bar: the 4 weeks before the focus, below one labelled Now
  ///
  /// In en, this message translates to:
  /// **'Before'**
  String get focusBefore;

  /// Selector label: the habit is optional on some of its weekdays. Short, a third of the width
  ///
  /// In en, this message translates to:
  /// **'Some days'**
  String get optionalSome;

  /// Selector label: the habit is optional on every day. Short, a third of the width
  ///
  /// In en, this message translates to:
  /// **'Every day'**
  String get optionalEvery;

  /// Below the choice when a habit is optional. Perfect days streak: days in a row with every habit done
  ///
  /// In en, this message translates to:
  /// **'Doesn\'t count towards perfect days streak. A miss still counts for this habit\'s own streak.'**
  String get optionalHint;

  /// Below the choice when a habit is not optional
  ///
  /// In en, this message translates to:
  /// **'It counts towards your perfect days whenever it\'s planned.'**
  String get optionalNeverHint;

  /// Below the choice, while no weekday is picked yet
  ///
  /// In en, this message translates to:
  /// **'Pick the days it\'s optional on.'**
  String get optionalPickDays;

  /// Button label: keep the habit planned on this weekday, but make it optional
  ///
  /// In en, this message translates to:
  /// **'Make optional'**
  String get weekdayMakeOptional;

  /// Button label: stop planning the habit on this weekday
  ///
  /// In en, this message translates to:
  /// **'Take off'**
  String get weekdayTakeOff;

  /// Title of a question: make the habit optional on this weekday
  ///
  /// In en, this message translates to:
  /// **'{day, select, mon{Make Mondays optional?} tue{Make Tuesdays optional?} wed{Make Wednesdays optional?} thu{Make Thursdays optional?} fri{Make Fridays optional?} sat{Make Saturdays optional?} weekend{Make weekends optional?} other{Make Sundays optional?}}'**
  String weekdayOptionalTitle(String day);

  /// Shown after a weekday was made optional, next to an Undo button
  ///
  /// In en, this message translates to:
  /// **'{day, select, mon{Mondays are optional now} tue{Tuesdays are optional now} wed{Wednesdays are optional now} thu{Thursdays are optional now} fri{Fridays are optional now} sat{Saturdays are optional now} weekend{Weekends are optional now} other{Sundays are optional now}}'**
  String weekdayOptionalDone(String day);

  /// Title of the evening sheet that lists several habits with a smaller goal for today
  ///
  /// In en, this message translates to:
  /// **'A lighter evening?'**
  String get lighterEveningTitle;

  /// Under the title. The change is for today only
  ///
  /// In en, this message translates to:
  /// **'Lower today\'s goal where it helps. Your usual goals stay.'**
  String get lighterEveningDesc;

  /// After today's goal was lowered, next to an Undo button
  ///
  /// In en, this message translates to:
  /// **'Today\'s goal: {goal}'**
  String lighterEveningGoalNow(String goal);

  /// After progress was logged from the sheet
  ///
  /// In en, this message translates to:
  /// **'Logged for today'**
  String get lighterEveningLogged;

  /// Evening notification: two habits that aren't done today, by name
  ///
  /// In en, this message translates to:
  /// **'{first} and {second} aren\'t done yet.'**
  String lighterEveningNotifTwo(String first, String second);

  /// Evening notification: more than two habits aren't done today, two by name. {count} is how many others
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{{first}, {second} and 1 more aren\'t done yet.} other{{first}, {second} and {count} more aren\'t done yet.}}'**
  String lighterEveningNotifMore(int count, String first, String second);

  /// Evening notification, a sentence after the habits that aren't done: their goals can be lowered for today only
  ///
  /// In en, this message translates to:
  /// **'Lower today\'s goals where it helps.'**
  String get lighterEveningNotifLower;

  /// Evening notification under 'Your 12-day streak ends tonight': a little progress on this habit keeps the streak
  ///
  /// In en, this message translates to:
  /// **'Even a little on {habit} keeps it going.'**
  String lighterEveningNotifStreak(String habit);

  /// Evening notification, the sentence after it: how many other habits can get a smaller goal for today
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 more habit can get a lighter goal.} other{{count} more habits can get a lighter goal.}}'**
  String lighterEveningNotifOthers(int count);

  /// Notification button label: opens the sheet to choose smaller goals for today. One short verb
  ///
  /// In en, this message translates to:
  /// **'Choose'**
  String get lighterEveningNotifChoose;

  /// Notification button label: closes the notification. Two short words
  ///
  /// In en, this message translates to:
  /// **'Not today'**
  String get lighterEveningNotifSkip;

  /// Title of the dialog before a running focus is stopped
  ///
  /// In en, this message translates to:
  /// **'Stop this focus?'**
  String get focusStopTitle;

  /// Text of the dialog before a running focus is stopped
  ///
  /// In en, this message translates to:
  /// **'The days you completed stay. You just won\'t get a result after the two weeks.'**
  String get focusStopText;

  /// Title above habits done far less often than in the 4 weeks before
  ///
  /// In en, this message translates to:
  /// **'Falling the most'**
  String get ideasFallingMost;

  /// Title above habits done somewhat less often than in the 4 weeks before
  ///
  /// In en, this message translates to:
  /// **'Falling a little'**
  String get ideasFallingLittle;

  /// Title above habits done on few of the last 28 days
  ///
  /// In en, this message translates to:
  /// **'Often missed'**
  String get ideasMissed;

  /// Title of the popup after an update, without a version
  ///
  /// In en, this message translates to:
  /// **'What\'s new'**
  String get whatsNewHeading;

  /// What's new popup: title of the screen about habits that are optional on some weekdays
  ///
  /// In en, this message translates to:
  /// **'Optional on the days you choose'**
  String get whatsNewOptionalTitle;

  /// What's new popup: text of the optional days screen
  ///
  /// In en, this message translates to:
  /// **'A habit can now be optional on just some days, like weekends.'**
  String get whatsNewOptionalDesc;

  /// In a small picture, below the name of an example habit. One line
  ///
  /// In en, this message translates to:
  /// **'Optional on weekends'**
  String get whatsNewOptionalWeekends;

  /// Name of an example habit in a picture. Goes into driverGoesWith
  ///
  /// In en, this message translates to:
  /// **'Meditation'**
  String get whatsNewMeditation;

  /// What's new popup: introduces the paid tier. {plus} is a badge with the name Habitt Plus
  ///
  /// In en, this message translates to:
  /// **'Meet {plus}'**
  String whatsNewPlusTitle(String plus);

  /// What's new popup, for people who already have Habitt Plus. {plus} is a badge with the name Habitt Plus
  ///
  /// In en, this message translates to:
  /// **'{plus} is yours'**
  String whatsNewPlusYoursTitle(String plus);

  /// What's new popup: what Habitt Plus adds. Everything outside of Habitt Plus is free
  ///
  /// In en, this message translates to:
  /// **'Insights into your habits, and sync on all your devices. Everything else stays free.'**
  String get whatsNewPlusDesc;

  /// Like whatsNewPlusDesc, for people who sync without Habitt Plus
  ///
  /// In en, this message translates to:
  /// **'Insights into your habits, and sync on all your devices. Your sync stays free until {date}.'**
  String whatsNewPlusSyncUntilDesc(String date);

  /// Like whatsNewPlusSyncUntilDesc, while the date isn't known
  ///
  /// In en, this message translates to:
  /// **'Insights into your habits, and sync on all your devices. Your sync stays free for now.'**
  String get whatsNewPlusSyncNowDesc;

  /// What's new popup, for people who already have Habitt Plus, most of them earlier supporters
  ///
  /// In en, this message translates to:
  /// **'Thank you for supporting Habitt! Insights and sync are included.'**
  String get whatsNewPlusYoursDesc;

  /// Button label: opens Insights. Half the width, so one short verb where it is longer
  ///
  /// In en, this message translates to:
  /// **'See Insights'**
  String get whatsNewSeeInsights;

  /// Yearly recap, a short animated story: first scene, under the year in very large numbers
  ///
  /// In en, this message translates to:
  /// **'Let’s look back'**
  String get recapStoryStart;

  /// Above a very large number, such as 1,131
  ///
  /// In en, this message translates to:
  /// **'Habits you completed in {year}'**
  String recapStoryCompleted(String year);

  /// Completed habits on an average day. count is a number like 3 or 2.5
  ///
  /// In en, this message translates to:
  /// **'About {count} a day'**
  String recapStoryPerDay(String count);

  /// Days on which at least one habit was done. Above a large number, such as 318
  ///
  /// In en, this message translates to:
  /// **'Days you showed up'**
  String get recapStoryDays;

  /// Days on which every habit was done
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 perfect day} other{{count} perfect days}}'**
  String recapStoryPerfectDays(int count);

  /// Title above the habits completed most often in the year
  ///
  /// In en, this message translates to:
  /// **'What you did most'**
  String get recapStoryMost;

  /// Yearly recap story: last scene, above the year in very large numbers
  ///
  /// In en, this message translates to:
  /// **'That was your year'**
  String get recapStoryEnd;

  /// Yearly recap story: last scene, above the button that opens the full recap page
  ///
  /// In en, this message translates to:
  /// **'There’s more in your recap'**
  String get recapStoryEndText;

  /// Button label at the end of the yearly recap story: opens the full recap, keep it short
  ///
  /// In en, this message translates to:
  /// **'See recap'**
  String get recapStoryOpen;

  /// Button label on the yearly recap card: plays the animated story again, one short verb
  ///
  /// In en, this message translates to:
  /// **'Play'**
  String get recapStoryPlay;

  /// Label of a small card, above a weekday such as Tuesday: the day of the week on which the most habits get done
  ///
  /// In en, this message translates to:
  /// **'Best weekday'**
  String get recapBestWeekday;

  /// Above a number of days: the most days in a row on which every habit was done. Use the same words as perfectDaysStreak
  ///
  /// In en, this message translates to:
  /// **'Longest perfect day streak'**
  String get recapPerfectStreak;

  /// Yearly recap story without Plus: below a large question mark, under the title 'Habit of the year'
  ///
  /// In en, this message translates to:
  /// **'Which one is it?'**
  String get recapStoryWhichOne;

  /// Below 'Which one is it?'
  ///
  /// In en, this message translates to:
  /// **'It was your strongest habit in {year}'**
  String recapStoryStrongest(String year);

  /// Button label, full width: opens the paywall. Plus is the paid tier, keep the word
  ///
  /// In en, this message translates to:
  /// **'Get Plus to find out'**
  String get recapStoryFindOut;

  /// Title above a list of what Plus adds to the yearly recap
  ///
  /// In en, this message translates to:
  /// **'There’s more to your {year}'**
  String recapStoryMore(String year);

  /// Below 'There’s more to your 2026': the results are calculated, Plus (the paid tier) shows them
  ///
  /// In en, this message translates to:
  /// **'It’s already worked out. Plus opens it.'**
  String get recapStoryMoreText;

  /// One thing Plus shows: habits done more often than the year before
  ///
  /// In en, this message translates to:
  /// **'Habits that went up'**
  String get recapStoryWentUp;

  /// One thing Plus shows: habits done less often than the year before. No blame
  ///
  /// In en, this message translates to:
  /// **'Habits that slipped'**
  String get recapStoryWentDown;

  /// On the yearly recap card after getting Plus: everything about the year can be seen now
  ///
  /// In en, this message translates to:
  /// **'Your full {year} is ready'**
  String recapFullReady(String year);

  /// Screen reader label of the button that turns the sound of the yearly recap story on and off
  ///
  /// In en, this message translates to:
  /// **'Sound'**
  String get recapStorySound;
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) => <String>[
    'bs',
    'de',
    'en',
    'es',
    'fr',
    'hi',
    'it',
    'pt',
    'tr',
    'zh',
  ].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'bs':
      return AppLocalizationsBs();
    case 'de':
      return AppLocalizationsDe();
    case 'en':
      return AppLocalizationsEn();
    case 'es':
      return AppLocalizationsEs();
    case 'fr':
      return AppLocalizationsFr();
    case 'hi':
      return AppLocalizationsHi();
    case 'it':
      return AppLocalizationsIt();
    case 'pt':
      return AppLocalizationsPt();
    case 'tr':
      return AppLocalizationsTr();
    case 'zh':
      return AppLocalizationsZh();
  }

  throw FlutterError(
    'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
