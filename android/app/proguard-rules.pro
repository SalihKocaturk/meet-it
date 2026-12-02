# WorkManager (google_mobile_ads üzerinden gelen androidx.work 2.7.0) Room ile
# WorkDatabase_Impl'i yansıma (reflection) ile oluşturur. AGP 9'un R8'i bu
# sınıfı/kurucusunu atınca uygulama açılışta "Failed to create an instance of
# androidx.work.impl.WorkDatabase" hatasıyla çöküyordu.
-keep class * extends androidx.room.RoomDatabase { <init>(); }
-keep class androidx.work.impl.WorkDatabase_Impl { *; }
