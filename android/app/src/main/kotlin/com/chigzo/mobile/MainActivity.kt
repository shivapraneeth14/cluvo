package com.chigzo.mobile

import android.content.Intent
import android.os.Build
import android.os.Bundle
import io.flutter.embedding.android.FlutterActivity
import java.lang.ref.WeakReference

class MainActivity : FlutterActivity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        // Android 12+ fades its launch screen out. The app's first frame is the
        // same picture, so hand over at once instead.
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            splashScreen.setOnExitAnimationListener { it.remove() }
        }

        // A link tapped while Razorpay's window is open starts a second copy of
        // this screen above the payment. Give the link to the first one, which
        // opens it after the payment, and close before Flutter starts here.
        val first = open.get()?.takeIf { it.taskId == taskId && !it.isFinishing && !it.isDestroyed }
        if (savedInstanceState == null && first != null) {
            finish()
            super.onCreate(null)
            if (intent.data != null) first.onNewIntent(intent)
            return
        }
        open = WeakReference(this)

        // Brought back after Android stopped the app: its first link is old, and
        // must not come before a payment that still needs its result.
        if (savedInstanceState != null) intent = Intent(intent).setData(null)
        super.onCreate(savedInstanceState)
    }

    private companion object {
        var open = WeakReference<MainActivity>(null)
    }
}
