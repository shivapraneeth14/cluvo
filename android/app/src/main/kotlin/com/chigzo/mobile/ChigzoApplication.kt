package com.chigzo.mobile

import android.app.Activity
import android.app.Application
import android.os.Bundle
import com.razorpay.CheckoutActivity
import java.util.UUID

class ChigzoApplication : Application() {
    // Android may stop the app while the customer pays in a UPI app, and then
    // bring Razorpay's window back in a new process. That window has lost its
    // link to the app and shows "Uh! oh!" for an order that is already paid.
    // Close it; the app asks the server for the result instead. A window opened
    // in this process stays, also when Android recreates it (dark mode, fonts).
    private val process = UUID.randomUUID().toString()

    override fun onCreate() {
        super.onCreate()
        registerActivityLifecycleCallbacks(object : ActivityLifecycleCallbacks {
            override fun onActivityCreated(activity: Activity, savedInstanceState: Bundle?) {
                if (activity !is CheckoutActivity || savedInstanceState == null) return
                if (savedInstanceState.getString(PROCESS) != process) activity.finish()
            }

            override fun onActivityStarted(activity: Activity) {}
            override fun onActivityResumed(activity: Activity) {}
            override fun onActivityPaused(activity: Activity) {}
            override fun onActivityStopped(activity: Activity) {}
            override fun onActivitySaveInstanceState(activity: Activity, outState: Bundle) {
                if (activity is CheckoutActivity) outState.putString(PROCESS, process)
            }

            override fun onActivityDestroyed(activity: Activity) {}
        })
    }

    private companion object {
        const val PROCESS = "chigzo_process"
    }
}
