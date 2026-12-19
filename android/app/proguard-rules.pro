# Release builds shrink and rename code with R8. These keep the classes that
# Android libraries load by name at app start, so the app can open.

# The ads SDK brings in WorkManager, which opens its Room database
# (androidx.work.impl.WorkDatabase_Impl) by name when the app starts. Without
# these rules R8 removes the constructor and the app closes at launch with
# "Failed to create an instance of androidx.work.impl.WorkDatabase".
-keep class * extends androidx.room.RoomDatabase { <init>(); }
-keep class androidx.work.impl.WorkDatabase_Impl { *; }
-keep class androidx.work.impl.** extends androidx.room.RoomDatabase { *; }

# Libraries that start themselves through androidx.startup at launch.
-keep class * implements androidx.startup.Initializer { <init>(); }
