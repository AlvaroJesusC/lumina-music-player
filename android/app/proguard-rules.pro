# Reglas ProGuard / R8 para Lumina Player
# Evita que R8 ofusque o elimine clases cargadas por reflexión en builds release
# (principalmente youtubedl-android, Jackson ObjectMapper/VideoInfo y commons-compress).

-keepattributes *Annotation*,Signature,InnerClasses,EnclosingMethod,Exceptions

# --- youtubedl-android (yt-dlp + FFmpeg + utilidades ZIP) ---
-keep class com.yausername.youtubedl_android.** { *; }
-keep interface com.yausername.youtubedl_android.** { *; }
-keep class com.yausername.youtubedl_common.** { *; }
-keep class com.yausername.ffmpeg.** { *; }

# --- Jackson (usado por YoutubeDL.static{} ObjectMapper y VideoInfo) ---
-keep class com.fasterxml.jackson.** { *; }
-keep interface com.fasterxml.jackson.** { *; }
-keepclassmembers class * {
    @com.fasterxml.jackson.annotation.* <fields>;
    @com.fasterxml.jackson.annotation.* <methods>;
    @com.fasterxml.jackson.annotation.* <init>(...);
}
-dontwarn com.fasterxml.jackson.**
-dontwarn java.beans.**
-dontwarn javax.xml.**
-dontwarn org.w3c.dom.**

# --- Apache Commons IO & Compress (extracción de libpython.zip.so / libffmpeg.zip.so) ---
-keep class org.apache.commons.compress.** { *; }
-keep class org.apache.commons.io.** { *; }
-dontwarn org.apache.commons.compress.**
-dontwarn org.apache.commons.io.**
-dontwarn org.tukaani.xz.**
-dontwarn org.brotli.**
-dontwarn com.github.luben.zstd.**

# --- Puente nativo y Activity principal de Lumina ---
-keep class com.example.lumina_player.MainActivity { *; }
-keep class com.example.lumina_player.YoutubeMp3Channel { *; }
-keep class com.example.lumina_player.YoutubeMp3Channel$* { *; }

# --- Plugins Audio / OTA (Flutter ya incluye sus propias reglas para io.flutter.**) ---
-keep class com.ryanheise.audioservice.** { *; }
-keep class com.ryanheise.just_audio.** { *; }
-keep class sk.fourq.otaupdate.** { *; }
-dontwarn com.google.android.play.core.**
