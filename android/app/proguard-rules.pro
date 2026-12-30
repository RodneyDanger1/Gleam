# Gleam (com.prismcascade.prism_cascade) R8 / ProGuard keep rules
-keep class com.prismcascade.prism_cascade.** { *; }

# Keep Google Mobile Ads & UMP classes
-keep class io.flutter.plugins.googlemobileads.** { *; }
-keep class com.google.android.gms.ads.** { public *; }
-keep class com.google.android.ump.** { public *; }

# Keep Google Play Billing & in_app_purchase Pigeon interfaces/models
-keep class io.flutter.plugins.inapppurchase.** { *; }
-keep class com.android.billingclient.api.** { *; }

# Keep Play Games Flutter plugin & models
-keep class com.abedalkareem.games_services.** { *; }

# Keep AndroidX Startup, WorkManager, Lifecycle & WebView reflection targets
-keep class androidx.startup.** { *; }
-keep class androidx.work.** { *; }
-keep class androidx.lifecycle.** { *; }
-keep class io.flutter.plugins.webviewflutter.** { *; }
-keep class kotlin.jvm.functions.** { *; }
