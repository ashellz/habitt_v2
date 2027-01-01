**Key Points**

- **Privacy-First:** Habitt works without an account. By default, everything stays on your device.
- **Optional Habitt Sync:** If you turn on Habitt Sync, your habits are end-to-end encrypted on your device before they reach our servers, and we can't read them. We store only what sync needs to run, such as your email address, an account ID and a list of your devices.
- **Optional Google Drive or iCloud Backup:** The data is encrypted on your device before it goes to your own cloud. We cannot read it.
- **Health Data (Optional):** If you choose to link a habit to Apple Health or Health Connect, Habitt reads that data on your device only to update your habit progress. It never reaches us in a form we can read, and it is never sold, used for ads, or written back.
- **Smartwatch Apps (Optional):** If you use Habitt on an Apple Watch or a Wear OS watch, today's habits and the changes you make on the watch travel only between your phone and your watch, never to us.
- **No Analytics/Ads:** We don’t track your behavior or show ads.
- **No Tracking, Not Sold:** We don’t use any data to track you, we never sell it or share it for advertising, and we store only what is needed for Habitt Sync to work.
- **Habitt Plus:** If you buy it, payment is handled by Apple or Google, and RevenueCat manages the status. We never see your card details.

### WHAT LEAVES YOUR DEVICE

You don't have to take our word for it: Habitt's [source code is public](https://github.com/ashellz/habitt_v2).

**Without an account, backup or a purchase, your habits stay on your device.** The app still talks to these services:

- **RevenueCat**, from the moment the app starts, to check whether you have Habitt Plus. It gets a random ID and basic technical details, such as the platform and app version, and like any server it sees your IP address.
- **Google (Firebase)**, whose libraries start with the app. Its App Check may contact Google to confirm that the app is genuine.

**Only if you use the feature:**

- **Habitt Sync:** your end-to-end encrypted habits and the account details in Section 4, to Google Cloud.
- **Google Drive or iCloud backup:** an encrypted backup file, to your own cloud.
- **Signing in:** your email address and account ID (Google, Apple or email).
- **Buying Habitt Plus:** the purchase, through Apple or Google and RevenueCat.
- **Watch apps:** today's habits, between your phone and your watch.
- **Links, support emails and bug reports:** only what you open or send yourself.

Section 4 has the details.

---

### FULL PRIVACY POLICY

**Effective Date:** May 9, 2026  
**Last Updated:** January 1, 2027

**1. INTRODUCTION**  
Habitt ("the App") is published by ThinkingApp (Legal Entity: Ibrahim Bećirović), based in Pordenone, Italy. We are committed to a "privacy-by-design" approach. This policy explains how we handle the very limited data involved in your use of the App.

**2. DATA CONTROLLER**  
Under the GDPR, ThinkingApp is the Data Controller. If you use Habitt Sync, we store your data on our servers in end-to-end encrypted form. We can't read your habit content, but that encrypted copy and the account details listed in Section 4 are still your personal data, and this policy covers them.

**3. DATA WE DO NOT COLLECT**  
We do not collect or store:

- Your habit names, logs, notes, or schedules in a form we can read. If you use Habitt Sync, we store them only end-to-end encrypted.
- Your location.
- Technical telemetry or usage analytics.
- Your health and fitness data in a form we can read (see Section 5).

**4. OPTIONAL DATA PROCESSING**

- **Habitt Sync:** Habitt Sync keeps your devices in sync in real time through our own servers on Google Cloud (Firebase). It needs a Habitt account: Google, Apple, or email and password.
    - **Encrypted, unreadable to us:** your habits, completions, notes, schedules, streak history, health-derived progress, your profile name and photo, the choices you make in Insights and the goal check-in, and the names of your devices. Your device compresses this data and encrypts it with AES-256-GCM, using a key that only your devices hold.
    - **Your key:** stays on your devices. You link a new device by scanning a QR code, or by entering a code and confirming the same six digits on both devices. We also store a copy of your key that is locked with your Recovery Code; without that code, the copy is useless to us. On iPhone and iPad, a copy of your key can also be kept in your iCloud Keychain so your other Apple devices can unlock Habitt Sync. If you lose all your devices and your Recovery Code, we cannot recover your synced data.
    - **Stored readable, because sync needs it:** your account ID; your email address and sign-in method, and your name if your sign-in provider shares it; a random ID for each linked device, its platform (for example iOS or Android), the app version, and when it was linked and last seen; the time and size of each encrypted change and backup; and your public keys, used to check device links. Short-lived linking sessions are deleted after 5 minutes.
    - **Security checks:** Firebase App Check confirms that requests come from the real Habitt app, using Google Play Integrity on Android and Apple App Attest or DeviceCheck on iPhone. Google processes your IP address to deliver the connection and may keep it briefly in its server logs. We don't store it with your data.
- **Cloud Backup:** If you enable Google Drive or iCloud backup, the App stores an encrypted backup file in your own Google Drive or iCloud. It includes your profile name and photo, and the choices you make in Insights and the goal check-in. All data is encrypted locally on your device before transfer. We do not hold the encryption keys and cannot access this data.
- **Smartwatch Apps:** If you install Habitt on an Apple Watch or a Wear OS watch (such as a Pixel Watch or Galaxy Watch), the phone app sends the watch a summary of today's habits (names, emoji, progress, completion and streak) so the watch can show them, and the watch sends back the habits you complete, un-complete or log there. This data goes directly between your phone and your watch and is never sent to us. On Apple Watch it uses Apple's WatchConnectivity. On Wear OS it uses the Wearable Data Layer of Google Play services: when your watch and phone are close it travels over Bluetooth or your local Wi-Fi, and when your watch is away from your phone but connected to Wi-Fi or a mobile network, Google relays it through its servers for your Google account, as it does for other phone–watch data such as notifications. Uninstalling Habitt from the watch removes the data stored there.
- **Authentication:** We use Firebase Authentication to log you in to your Habitt account, which you can create on its own or for Habitt Sync, and which connecting Google Drive creates if you are not logged in. It stores your email address and account ID, and your name if your sign-in provider shares it. If you are logged in without using Habitt Sync, Google Drive or iCloud backup, the name you set in your profile is also stored with your account, where we can read it. It stays there if you turn on sync later, and is deleted with your account. Your profile photo is never stored in a form we can read. If you are not logged in, your name and photo stay on your device or in your own encrypted backup.
- **Payments:** If you buy Habitt Plus, processing is handled by Apple App Store/Google Play Store and RevenueCat. We see only a transaction ID and subscription status; we never see your credit card details. Without a Habitt account, RevenueCat knows you by a random ID. If you are signed in (for Habitt Sync, Google Drive backup or to share Habitt Plus), it gets your account ID instead, so Habitt Plus works on all your devices, and we store with your account whether Habitt Plus is active, when it ends or renews, whether it is a trial and whether you have ever paid.
- **Account Emails:** If you use Habitt Sync, we email your account address about your access: before syncing without Habitt Plus ends, when your access has ended, before we delete your synced data, and before a trial or subscription renews. We send no marketing emails. We store which of these emails we sent.

**5. HEALTH DATA (APPLE HEALTH & HEALTH CONNECT)**  
Habitt offers an optional feature that lets you link individual habits to health and fitness data stored on your phone, either in Apple Health (iOS) or Health Connect (Android). This feature is entirely opt-in: Habitt asks for access only when you link a habit to a health metric (or accept the in-app offer to do so for a premade habit), and you can decline or revoke access at any time.

- **What we access (read-only):** Depending on the habit you link, steps, sleep (including sleep and wake times), exercise minutes, workouts (type, start and end time, duration), mindful minutes, and active or total calories burned. On Android, Habitt also requests the Activity Recognition permission, which Health Connect's step data relies on. Habitt only reads the metrics you link to a habit.
- **Why we access it:** Solely to fill in your habit progress automatically, for example marking a "10,000 steps" or "sleep 8 hours" habit as complete without manual entry, and to show that habit's progress, history and streaks inside the App. This is the only purpose.
- **How it is handled:** Health data is read on your device when you open or resume the App, and the resulting progress values are stored locally in the App, like any other habit entry. If you turn on Habitt Sync, these progress values are part of your end-to-end encrypted sync data, and we can't read them. Habitt never writes data to Apple Health or Health Connect.
- **What we do not do:** We do not send health data to our servers in a form we can read, sell it, share it with third parties, or use it for advertising, marketing, profiling, credit or insurance decisions, or analytics. We do not use it to train AI or machine-learning models.
- **Backups and sync:** If you turn on Habitt Sync, Google Drive or iCloud backup, or create a local backup file, the progress stored in your habits is included. Habitt Sync and cloud backups are encrypted on your device before upload, and we cannot read them.
- **Your control:** You can unlink a habit from health data at any time in the habit's settings, and you can withdraw access in Apple Health (Settings > Health > Data Access & Devices) or Health Connect (Settings > Health Connect > App permissions). Deleting the App or using "Wipe All Data" removes all locally stored progress. Data inside Apple Health or Health Connect itself remains under your control there.
- **Compliance:** Habitt's use of information received from Health Connect adheres to the Google Play User Data Policy, including the Limited Use requirements. Habitt's use of Apple HealthKit data complies with Apple's HealthKit guidelines: it is used only to provide the health and fitness features described above, it is never shared with third parties, and it leaves your device only end-to-end encrypted, inside backups or Habitt Sync that you turn on.

**6. LEGAL BASIS (GDPR)**  
We process data based on:

- **Contract:** To run your Habitt account and Habitt Sync, and to fulfill your Habitt Plus purchase (Art. 6(1)(b)).
- **Consent:** When you choose to link your Google Drive or iCloud (Art. 6(1)(a)), and, for health data (a special category of data under Article 9 GDPR), your explicit consent when you grant Habitt access to Apple Health or Health Connect, including when that progress is synced (Art. 9(2)(a)). You can withdraw it at any time by revoking access.
- **Legitimate interest:** To protect Habitt Sync from abuse with the security checks described in Section 4 (Art. 6(1)(f)).

**7. DATA RETENTION & DELETION**

- **Local Data:** You may delete your data at any time by uninstalling the App or using the "Wipe All Data" button within settings.
- **Google Drive and iCloud Backups:** You can delete the backup files directly from your Google Drive or iCloud.
- **Habitt Sync:** Each synced change is deleted once it is included in a full backup, and after 7 days at the latest. We keep your 3 most recent encrypted full backups. A device's entry is deleted when you remove that device. Everything else is kept while you have a Habitt account and access to Habitt Sync. If you don't have Habitt Plus, or your subscription ends, we delete your synced data after 30 days if you never paid, or 90 days if you have ever paid, counted from the day our servers notice it. Data on your devices is not affected.
- **Deleting Your Account:** In Habitt, open your profile, tap the profile button and choose Delete account. This deletes your Habitt account and everything stored for it on our servers, and, if you signed in with Apple, revokes Habitt's Sign in with Apple access. Data on your devices stays until you delete it. You can also follow the steps on our [account deletion page](delete-account.html) or ask us by email (see Section 11); we handle email requests within 30 days. We don't keep server backups, so deleted data can't be restored.
- **Subscriptions:** Deleting your account doesn't cancel a subscription. Cancel it in your App Store or Google Play settings.

**8. THIRD-PARTY PROVIDERS**  
We use the following processors:

- **Google Cloud and Firebase:** Authentication, Cloud Firestore, Cloud Storage, Cloud Functions, and App Check, under Google's Cloud Data Processing Addendum. Firestore and Cloud Functions run in Belgium (europe-west1); stored files are in the EU.
- **Google:** Google Drive (your own Drive, only if you choose Drive backup), Google Play (payments, Play Integrity), and Google Play services (Wear OS Data Layer, only if you use the Wear OS app; see Section 4).
- **Apple:** Sign in with Apple, iCloud and iCloud Keychain (only if you use them), App Attest and DeviceCheck, and App Store payments.
- **RevenueCat:** For managing the purchase and status of Habitt Plus.
- **Google (Gmail):** For sending the account emails described in Section 4. It gets your email address and the text of the email, and a copy stays in the account we send from.

**9. CHILDREN’S PRIVACY**  
The App is not marketed to children under 13. Given our local-first nature, we do not knowingly collect personal data from children.

**10. YOUR RIGHTS**  
You can ask us to access, correct, export, or delete your personal data, or object to how we use it, by writing to the contact address below. To export your habits, create a local backup file in Habitt. To erase everything, use Delete account. Your synced habit content is encrypted with keys we don't have, so we can give you the account details we hold, but not a readable copy of your habits. You can also complain to the Italian data protection authority (Garante per la protezione dei dati personali) or the one where you live.

**11. CONTACT**  
For privacy inquiries, contact: [ibrsboy32@proton.me](mailto:ibrsboy32@proton.me).
