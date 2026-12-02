package com.tunnaduong.seeli.ui.screens

import android.content.Intent
import android.provider.Settings
import androidx.compose.foundation.Image
import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.outlined.CameraAlt
import androidx.compose.material.icons.outlined.Check
import androidx.compose.material.icons.outlined.Lock
import androidx.compose.material.icons.outlined.LockOpen
import androidx.compose.material3.AlertDialog
import androidx.compose.material3.Icon
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableLongStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.asImageBitmap
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.core.graphics.drawable.toBitmap
import androidx.lifecycle.compose.LifecycleResumeEffect
import com.tunnaduong.seeli.core.AppLock
import com.tunnaduong.seeli.core.AppStore
import com.tunnaduong.seeli.core.L10n
import com.tunnaduong.seeli.core.Route
import com.tunnaduong.seeli.core.t
import com.tunnaduong.seeli.core.tf
import com.tunnaduong.seeli.ui.Leading
import com.tunnaduong.seeli.ui.PrimaryButton
import com.tunnaduong.seeli.ui.Seeli
import com.tunnaduong.seeli.ui.SeeliScreen
import com.tunnaduong.seeli.ui.seeliCard
import com.tunnaduong.seeli.ui.tap
import com.tunnaduong.seeli.ui.ts
import kotlinx.coroutines.delay
import java.text.DateFormat
import java.util.Date

/** Pick the apps to lock, turn the lock on, choose how long one new photo opens them for. */
@Composable
fun AppLockScreen() {
    val context = LocalContext.current
    var serviceOn by remember { mutableStateOf(AppLock.serviceEnabled(context)) }
    var disclosure by remember { mutableStateOf(false) }
    var now by remember { mutableLongStateOf(System.currentTimeMillis()) }
    val installed = remember { AppLock.targets.filter { AppLock.isInstalled(context, it) } }
    // Show every app I could lock; the ones on this phone first.
    val shown = remember { installed + AppLock.targets.filterNot { it in installed } }

    LifecycleResumeEffect(Unit) {
        serviceOn = AppLock.serviceEnabled(context)
        // Came back from Accessibility settings with the service on: finish turning the lock on.
        if (serviceOn && AppLock.pendingEnable) { AppLock.pendingEnable = false; AppLock.turn(true) }
        now = System.currentTimeMillis()
        onPauseOrDispose {}
    }
    LaunchedEffect(Unit) { while (true) { delay(15_000); now = System.currentTimeMillis() } }

    val active = AppLock.enabled && serviceOn
    val unlocked = AppLock.unlockedUntil > now

    SeeliScreen("LOCK", t("lock.subtitle"), Leading.BACK) {
        Column(Modifier.weight(1f).verticalScroll(rememberScrollState()).padding(horizontal = 24.dp).padding(bottom = 20.dp),
            verticalArrangement = Arrangement.spacedBy(14.dp)) {
            Column(Modifier.fillMaxWidth().seeliCard(Seeli.Card, border = false).padding(18.dp), verticalArrangement = Arrangement.spacedBy(10.dp)) {
                Icon(if (active && !unlocked) Icons.Outlined.Lock else Icons.Outlined.LockOpen, null, tint = Seeli.Green, modifier = Modifier.size(28.dp))
                Text(t("lock.intro.title"), style = ts(17, FontWeight.SemiBold, Seeli.Ink))
                Text(t("lock.intro.body"), style = ts(13, color = Seeli.Muted))
            }

            Group(t("lock.apps")) {
                shown.forEach { target ->
                    val on = target.name in AppLock.picked
                    val icon = remember(target) { AppLock.appIcon(context, target)?.toBitmap(96, 96)?.asImageBitmap() }
                    Row(Modifier.fillMaxWidth().tap { AppLock.toggle(target.name) }.padding(vertical = 4.dp),
                        verticalAlignment = Alignment.CenterVertically) {
                        Box(Modifier.size(32.dp).clip(RoundedCornerShape(8.dp)).background(Seeli.Card), contentAlignment = Alignment.Center) {
                            if (icon != null) Image(icon, null, Modifier.size(32.dp))
                            else Text(target.name.take(1), style = ts(14, FontWeight.SemiBold, Seeli.Muted))
                        }
                        Text(target.name, style = ts(15, color = if (target in installed) Seeli.Ink else Seeli.Muted),
                            modifier = Modifier.weight(1f).padding(start = 12.dp))
                        Box(Modifier.size(22.dp).clip(RoundedCornerShape(6.dp)).background(if (on) Seeli.Green else Color.Transparent)
                            .then(if (on) Modifier else Modifier.seeliCard(Color.Transparent, 6.dp)), contentAlignment = Alignment.Center) {
                            if (on) Icon(Icons.Outlined.Check, null, tint = Seeli.OnGreen, modifier = Modifier.size(16.dp))
                        }
                    }
                }
            }

            Group(t("lock.duration")) {
                Row(Modifier.fillMaxWidth().clip(RoundedCornerShape(10.dp)).background(Seeli.Card).padding(2.dp)) {
                    AppLock.durations.forEach { m ->
                        val on = AppLock.minutes == m
                        Box(Modifier.weight(1f).clip(RoundedCornerShape(8.dp)).background(if (on) Seeli.Surface else Color.Transparent)
                            .tap { AppLock.chooseMinutes(m) }.padding(vertical = 8.dp), contentAlignment = Alignment.Center) {
                            Text(tf("lock.minutes", m), style = ts(13, if (on) FontWeight.SemiBold else FontWeight.Normal, Seeli.Ink))
                        }
                    }
                }
                Text(t("lock.duration.hint"), style = ts(11, color = Seeli.Muted))
            }

            Group(t("lock.title")) {
                ToggleRow(t("lock.toggle"), active) { on ->
                    if (!on) { AppLock.turn(false); AppLock.pendingEnable = false }
                    else if (serviceOn) AppLock.turn(true)
                    else disclosure = true
                }
                if (AppLock.enabled && !serviceOn) {
                    Text(t("lock.service.off"), style = ts(12, color = Color(0xFFA0522D)),
                        modifier = Modifier.tap { disclosure = true })
                } else if (active) {
                    val time = DateFormat.getTimeInstance(DateFormat.SHORT, L10n.language.locale).format(Date(AppLock.unlockedUntil))
                    Text(if (unlocked) tf("lock.status.open", time) else t("lock.status.locked"),
                        style = ts(12, color = if (unlocked) Seeli.Green else Seeli.Muted))
                }
            }
        }

        if (active && !unlocked && AppLock.picked.isNotEmpty()) {
            PrimaryButton(onClick = { AppStore.setPath(Route.Camera) }, modifier = Modifier.padding(horizontal = 24.dp).padding(bottom = 12.dp)) {
                Row(verticalAlignment = Alignment.CenterVertically) {
                    Icon(Icons.Outlined.CameraAlt, null, Modifier.size(20.dp))
                    Text(t("lock.takePhoto"), Modifier.padding(start = 8.dp))
                }
            }
        }
    }

    // Google Play: say plainly what the accessibility service sees before sending people to turn it on.
    if (disclosure) {
        AlertDialog(
            onDismissRequest = { disclosure = false },
            containerColor = Seeli.BG,
            title = { Text(t("lock.disclosure.title"), style = ts(17, FontWeight.SemiBold, Seeli.Ink)) },
            text = { Text(t("lock.disclosure.body"), style = ts(14, color = Seeli.Ink)) },
            confirmButton = {
                TextButton({
                    disclosure = false
                    AppLock.pendingEnable = true
                    context.startActivity(Intent(Settings.ACTION_ACCESSIBILITY_SETTINGS).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK))
                }) { Text(t("lock.disclosure.agree"), color = Seeli.Green) }
            },
            dismissButton = { TextButton({ disclosure = false }) { Text(t("common.cancel"), color = Seeli.Ink) } },
        )
    }
}
