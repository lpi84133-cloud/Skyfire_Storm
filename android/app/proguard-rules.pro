# Flutter engine & embedding
-keep class io.flutter.** { *; }
-keep class io.flutter.plugins.** { *; }
-keep class io.flutter.embedding.** { *; }
-dontwarn io.flutter.**

# WebView (webview_flutter)
-keep class android.webkit.** { *; }
-dontwarn android.webkit.**

# Keep annotations and native method names
-keepattributes *Annotation*
-keepclasseswithmembernames class * {
    native <methods>;
}
