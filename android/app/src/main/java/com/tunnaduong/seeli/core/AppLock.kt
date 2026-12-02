package com.tunnaduong.seeli.core

import android.content.ComponentName
import android.content.Context
import android.content.pm.PackageManager
import android.provider.Settings
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue

/**
 * App lock: the apps I pick (Instagram, Facebook…) stay locked until I take a new photo on SEELI.
 * A photo opens them for a while, then [AppLockService] locks them again.
 * Same behaviour as the iOS app, which uses Screen Time instead of an accessibility service.
 */
object AppLock {
    private const val PREFS = "seeli.lock"

    /** Apps SEELI can lock, by display name, with every package that app ships as. */
    data class Target(val name: String, val packages: List<String>)

    val targets = listOf(
        Target("Instagram", listOf("com.instagram.android", "com.instagram.lite")),
        Target("Facebook", listOf("com.facebook.katana", "com.facebook.lite")),
        Target("Messenger", listOf("com.facebook.orca", "com.facebook.mlite")),
        Target("Threads", listOf("com.instagram.barcelona")),
        Target("TikTok", listOf("com.zhiliaoapp.musically", "com.ss.android.ugc.trill")),
        Target("X", listOf("com.twitter.android")),
        Target("YouTube", listOf("com.google.android.youtube")),
    )

    val durations = listOf(15, 30, 60)

    private lateinit var appContext: Context
    private fun prefs() = appContext.getSharedPreferences(PREFS, Context.MODE_PRIVATE)

    // Observable for the settings screen.
    var enabled by mutableStateOf(false); private set
    var picked by mutableStateOf(setOf<String>()); private set
    var minutes by mutableStateOf(30); private set
    var unlockedUntil by mutableStateOf(0L); private set
    /** Turning on waits for the accessibility service to be switched on in system settings. */
    var pendingEnable = false

    fun init(context: Context) {
        if (::appContext.isInitialized) return
        appContext = context.applicationContext
        val p = prefs()
        enabled = p.getBoolean("enabled", false)
        // First run: Instagram and Facebook are picked.
        picked = p.getStringSet("picked", null) ?: setOf("Instagram", "Facebook")
        minutes = p.getInt("minutes", 30).takeIf { it in durations } ?: 30
        unlockedUntil = p.getLong("until", 0L)
    }

    fun turn(on: Boolean) {
        enabled = on
        if (!on) unlockedUntil = 0L
        save()
    }

    fun toggle(name: String) {
        picked = if (name in picked) picked - name else picked + name
        save()
    }

    fun chooseMinutes(m: Int) { minutes = m; save() }

    private fun save() {
        prefs().edit()
            .putBoolean("enabled", enabled)
            .putStringSet("picked", picked)
            .putInt("minutes", minutes)
            .putLong("until", unlockedUntil)
            .apply()
    }

    val isUnlocked get() = unlockedUntil > System.currentTimeMillis()

    private val lockedPackages: Set<String>
        get() = targets.filter { it.name in picked }.flatMap { it.packages }.toSet()

    /** Should opening this package show the lock screen right now? */
    fun shouldLock(packageName: String?): Boolean =
        packageName != null && enabled && !isUnlocked && packageName in lockedPackages

    fun displayName(packageName: String?): String? = targets.firstOrNull { packageName in it.packages }?.name

    /** A new photo was taken: open the locked apps for [minutes]. Returns the relock time, or null. */
    fun unlockForNewPhoto(): Long? {
        if (!enabled || picked.isEmpty()) return null
        unlockedUntil = System.currentTimeMillis() + minutes * 60_000L
        save()
        AppLockService.scheduleRelock(unlockedUntil)
        return unlockedUntil
    }

    fun isInstalled(context: Context, target: Target): Boolean = target.packages.any {
        runCatching { context.packageManager.getPackageInfo(it, 0) }.isSuccess
    }

    fun appIcon(context: Context, target: Target) = target.packages.firstNotNullOfOrNull {
        try { context.packageManager.getApplicationIcon(it) } catch (_: PackageManager.NameNotFoundException) { null }
    }

    /** Is SEELI's accessibility service switched on in system settings? */
    fun serviceEnabled(context: Context): Boolean {
        val mine = ComponentName(context, AppLockService::class.java).flattenToString()
        val list = Settings.Secure.getString(context.contentResolver, Settings.Secure.ENABLED_ACCESSIBILITY_SERVICES) ?: return false
        return list.split(':').any { it.equals(mine, ignoreCase = true) }
    }
}
