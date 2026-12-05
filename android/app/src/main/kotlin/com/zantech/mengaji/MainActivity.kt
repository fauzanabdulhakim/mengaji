package com.zantech.mengaji

import android.os.Bundle
import android.util.Log
import com.ryanheise.audioservice.AudioServiceActivity

class MainActivity : AudioServiceActivity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        try {
            AdhanDailyAlarmReceiver.scheduleNextDailyJob(this)
            Log.i("MainActivity", "Successfully scheduled AdhanDailyAlarmReceiver next daily job")
        } catch (e: Exception) {
            Log.e("MainActivity", "Failed to schedule AdhanDailyAlarmReceiver next daily job", e)
        }
    }
}
