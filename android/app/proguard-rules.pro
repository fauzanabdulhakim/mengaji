# Flutter Local Notifications - Jangan hapus/obfuscate kelas ini
-keep class com.dexterous.** { *; }
-keep class com.dexterous.flutterlocalnotifications.** { *; }
-keep class com.dexterous.flutterlocalnotifications.ActionBroadcastReceiver { *; }
-keep class com.dexterous.flutterlocalnotifications.ScheduledNotificationBootReceiver { *; }
-keep class com.dexterous.flutterlocalnotifications.ScheduledNotificationReceiver { *; }

# Audio Service - Jangan hapus/obfuscate kelas ini
-keep class com.ryanheise.audioservice.** { *; }
-keep class com.ryanheise.audioservice.AudioService { *; }
-keep class com.ryanheise.audioservice.MediaButtonReceiver { *; }

# Just Audio - Jangan hapus/obfuscate
-keep class com.google.android.exoplayer2.** { *; }
-keep class androidx.media3.** { *; }
-keep class com.ryanheise.just_audio.** { *; }

# Geolocator
-keep class com.baseflow.geolocator.** { *; }

# Gson (jika digunakan oleh library)
-keepattributes Signature
-keepattributes *Annotation*
-keepattributes EnclosingMethod
-keepattributes InnerClasses
-dontwarn sun.misc.**
-keep class com.google.gson.stream.** { *; }

# Flutter
-keep class io.flutter.app.** { *; }
-keep class io.flutter.plugin.** { *; }
-keep class io.flutter.util.** { *; }
-keep class io.flutter.view.** { *; }
-keep class io.flutter.** { *; }
-keep class io.flutter.plugins.** { *; }
-keep class io.flutter.embedding.** { *; }

# Notification Receivers - penting untuk notifikasi terjadwal
-keep class * extends android.content.BroadcastReceiver { *; }

# Services - penting untuk background audio
-keep class * extends android.app.Service { *; }

# Timezone - untuk penjadwalan notifikasi
-keep class com.baseflow.** { *; }
-keep class org.threeten.** { *; }

# Permission Handler
-keep class com.baseflow.permissionhandler.** { *; }

# AndroidX Media
-keep class androidx.media.** { *; }
-keep class android.support.v4.media.** { *; }

# WorkManager (jika digunakan)
-keep class androidx.work.** { *; }

# AlarmManager receivers
-keep class android.app.AlarmManager { *; }

# Jangan hapus method yang dipanggil dari Dart
-keepclassmembers class * {
    @android.webkit.JavascriptInterface <methods>;
}

# Keep native methods
-keepclasseswithmembernames class * {
    native <methods>;
}

# Keep Parcelables
-keepclassmembers class * implements android.os.Parcelable {
    public static final android.os.Parcelable$Creator CREATOR;
}

# Keep R class
-keepclassmembers class **.R$* {
    public static <fields>;
}

# Keep Serializable
-keepclassmembers class * implements java.io.Serializable {
    static final long serialVersionUID;
    private static final java.io.ObjectStreamField[] serialPersistentFields;
    private void writeObject(java.io.ObjectOutputStream);
    private void readObject(java.io.ObjectInputStream);
    java.lang.Object writeReplace();
    java.lang.Object readResolve();
}

# Ignore warnings untuk library tertentu
-dontwarn org.bouncycastle.**
-dontwarn org.conscrypt.**
-dontwarn org.openjsse.**
-dontwarn javax.annotation.**

# Google Play Core & Dynamic Features (Fix for R8 Missing Classes)
-keep class com.google.android.play.core.splitcompat.** { *; }
-dontwarn com.google.android.play.core.splitcompat.**
-keep class com.google.android.play.core.splitinstall.** { *; }
-dontwarn com.google.android.play.core.splitinstall.**
-dontwarn com.google.android.play.core.tasks.**
-dontwarn io.flutter.embedding.engine.deferredcomponents.**
