# Room constructs the WorkManager database by reflection during Android startup.
# R8 full mode must retain its public no-argument constructor in release builds.
-keep class androidx.work.impl.WorkDatabase_Impl {
    public <init>();
}
