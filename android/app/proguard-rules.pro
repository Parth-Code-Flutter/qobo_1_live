# ZEGOCLOUD SDK ProGuard rules to prevent runtime crashes caused by obfuscation
-keep class **.zego.** { *; }

# flutter_callkit_incoming — incoming 1:1 call UI
-keep class com.hiennv.flutter_callkit_incoming.** { *; }

# Razorpay Checkout on Android release builds
-keepattributes *Annotation*
-dontwarn com.razorpay.**
-keep class com.razorpay.** {*;}
-optimizations !method/inlining/
-keepclasseswithmembers class * {
  public void onPayment*(...);
}
