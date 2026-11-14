package com.example.studyapp

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent

/** 开机 / 换机后把还没到的闹钟重新挂上（AlarmManager 的闹钟重启即失效） */
class CountdownBootReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        when (intent.action) {
            Intent.ACTION_BOOT_COMPLETED,
            Intent.ACTION_MY_PACKAGE_REPLACED,
            "android.intent.action.QUICKBOOT_POWERON" -> CountdownAlarms.restoreAfterBoot(context)
        }
    }
}
