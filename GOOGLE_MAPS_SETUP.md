# How to Get a Google Maps API Key

To use Google Maps in your Flutter app, you need an API Key from the Google Cloud Console. Follow these steps:

## 1. Create a Project on Google Cloud Platform
1. Go to the [Google Cloud Console](https://console.cloud.google.com/).
2. Click the **Project Dropdown** (top left) and select **New Project**.
3. Name your project (e.g., "Realty Soln Maps") and click **Create**.

## 2. Enable the Maps SDKs
1. In the sidebar, go to **APIs & Services** > **Library**.
2. Search for **"Maps SDK for Android"**.
3. Click on it and press **Enable**.
4. Go back to the Library, search for **"Maps SDK for iOS"**, and **Enable** it as well.

## 3. Create an API Key
1. In the sidebar, go to **APIs & Services** > **Credentials**.
2. Click **+ CREATE CREDENTIALS** (top of the screen) > **API key**.
3. Your new API Key will be displayed. **Copy this key.**

## 4. Add the Key to Your App

### For Android
1. Open the file: `android/app/src/main/AndroidManifest.xml`
2. Find the line that says:
   ```xml
   <meta-data android:name="com.google.android.geo.API_KEY" android:value="YOUR_GOOGLE_MAPS_API_KEY_HERE" />
   ```
3. Replace `YOUR_GOOGLE_MAPS_API_KEY_HERE` with your copied key.

### For iOS
1. Open the file: `ios/Runner/AppDelegate.swift`
2. Import Google Maps:
   ```swift
   import GoogleMaps
   ```
3. Inside `application(_:didFinishLaunchingWithOptions:)`, add:
   ```swift
   GMSServices.provideAPIKey("YOUR_GOOGLE_MAPS_API_KEY_HERE")
   ```
   *(Note: You usually need to verify this step if you have build issues on iOS).*

## 5. (Optional but Recommended) Restrict Your Key
To prevent others from using your key:
1. Go back to the **Credentials** page and click on your API Key name.
2. Under **Application restrictions**, select **Android apps**.
3. Click **Add an item** and enter your package name: `com.example.realty_soln` (check your `AndroidManifest.xml` to be sure, usually line 2 `package="..."` or in `build.gradle`).
4. You will also need your **SHA-1 fingerprint** (run `cd android && ./gradlew signingReport` to find it).

**That's it! Restart your app (`flutter run`) to see the map.**
