package com.tunnaduong.seeli.core

import android.accessibilityservice.AccessibilityService
import android.content.Intent
import android.os.Handler
import android.os.Looper
import android.view.accessibility.AccessibilityEvent
import com.tunnaduong.seeli.LockActivity

/**
 * Watches which app comes to the front — only its package name, never what is on screen —
 * and covers a locked app with [LockActivity] until a new SEELI photo unlocks it.
 */
class AppLockService : AccessibilityService() {
    private val handler = Handler(Looper.getMainLooper())
    private var frontPackage: String? = null
    private var lastShown = 0L

    override fun onServiceConnected() {
        super.onServiceConnected()
        instance = this
        AppLock.init(this)
        L10n.syncFromPrefs(this)
        if (AppLock.isUnlocked) scheduleRelock(AppLock.unlockedUntil)
    }

    override fun onAccessibilityEvent(event: AccessibilityEvent?) {
        if (event?.eventType != AccessibilityEvent.TYPE_WINDOW_STATE_CHANGED) return
        val pkg = event.packageName?.toString() ?: return
        // Keyboards and the system UI float over the app underneath; they don't change the front app.
        if (pkg == packageName || pkg == "com.android.systemui" || "inputmethod" in pkg || "keyboard" in pkg) {
            if (pkg == packageName) frontPackage = pkg
            return
        }
        frontPackage = pkg
        checkFront()
    }

    private fun checkFront() {
        val pkg = frontPackage
        if (!AppLock.shouldLock(pkg)) return
        val now = System.currentTimeMillis()
        if (now - lastShown < 700) return
        lastShown = now
        startActivity(Intent(this, LockActivity::class.java)
            .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP or Intent.FLAG_ACTIVITY_NO_ANIMATION)
            .putExtra(LockActivity.EXTRA_PACKAGE, pkg))
    }

    private val relock = Runnable { checkFront() }

    override fun onInterrupt() {}

    override fun onDestroy() {
        handler.removeCallbacks(relock)
        if (instance === this) instance = null
        super.onDestroy()
    }

    companion object {
        private var instance: AppLockService? = null

        /** When the time a photo bought runs out, lock the app I'm still in. */
        fun scheduleRelock(at: Long) {
            val s = instance ?: return
            s.handler.removeCallbacks(s.relock)
            s.handler.postDelayed(s.relock, (at - System.currentTimeMillis()).coerceAtLeast(0) + 500)
        }
    }
}
