# Keep MediaPipe JNI & tasks vision classes
-keep class com.google.mediapipe.** { *; }
-dontwarn com.google.mediapipe.**

# Keep CameraX classes
-keep class androidx.camera.** { *; }

# Keep Flutter wrapper & native method channel classes
-keep class io.flutter.** { *; }
-keep class com.example.kamerakita_mobile.** { *; }
-dontwarn com.google.android.play.core.**
