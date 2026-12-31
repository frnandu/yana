# Add project specific ProGuard rules here.
# You can control the set of applied configuration files using the
# proguardFiles setting in build.gradle.
#
# For more details, see
#   http://developer.android.com/guide/developing/tools/proguard.html

# preserve access to native classses
#-keep class fr.acinq.secp256k1.** { *; }

# AGP 9 dropped proguard-android.txt (which had -dontoptimize). Keep the previous
# non-optimizing R8 behaviour until release builds are verified with optimization on.
-dontoptimize
