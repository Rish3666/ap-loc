-dontwarn okhttp3.**
-dontwarn okio.**

# Keep kotlinx.serialization runtime & generated serializers
-keepattributes *Annotation*, InnerClasses
-dontnote kotlinx.serialization.AnnotationsKt
-keepclassmembers class kotlinx.serialization.json.** {
    *** Companion;
}
-keepclasseswithmembers class kotlinx.serialization.json.** {
    kotlinx.serialization.KSerializer serializer(...);
}
-keep,includedescriptorclasses class app.knockit.**$$serializer { *; }
-keepclassmembers class app.knockit.** {
    *** Companion;
}
-keepclasseswithmembers class app.knockit.** {
    kotlinx.serialization.KSerializer serializer(...);
}
