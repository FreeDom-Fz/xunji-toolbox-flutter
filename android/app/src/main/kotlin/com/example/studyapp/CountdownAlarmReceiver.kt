package com.example.studyapp

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent

/** 闹钟到点：直接发一条通知（不做链式重排，App 下次打开会重排下一次） */
class CountdownAlarmReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        val id = intent.getIntExtra("id", 0)
        val title = intent.getStringExtra("title") ?: "倒计时"
        val body = intent.getStringExtra("body") ?: "时间到了"
        CountdownAlarms.notifyNow(context, title, body, id)
    }
}
