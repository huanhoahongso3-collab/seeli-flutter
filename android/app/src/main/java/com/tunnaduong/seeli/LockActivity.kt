package com.tunnaduong.seeli

import android.content.Intent
import android.net.Uri
import android.os.Bundle
import androidx.activity.ComponentActivity
import androidx.activity.compose.BackHandler
import androidx.activity.compose.setContent
import androidx.activity.enableEdgeToEdge
import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.systemBarsPadding
import androidx.compose.material3.Text
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.dp
import com.tunnaduong.seeli.core.AppLock
import com.tunnaduong.seeli.core.L10n
import com.tunnaduong.seeli.core.t
import com.tunnaduong.seeli.core.tf
import com.tunnaduong.seeli.ui.EyeLogo
import com.tunnaduong.seeli.ui.Gap
import com.tunnaduong.seeli.ui.PrimaryButton
import com.tunnaduong.seeli.ui.Seeli
import com.tunnaduong.seeli.ui.SeeliTheme
import com.tunnaduong.seeli.ui.tap
import com.tunnaduong.seeli.ui.ts

/** Covers a locked app (Instagram, Facebook…) until a new photo on SEELI opens it. */
class LockActivity : ComponentActivity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        enableEdgeToEdge()
        L10n.syncFromPrefs(this)
        AppLock.init(this)
        setContent { SeeliTheme { LockScreen() } }
    }

    override fun onResume() {
        super.onResume()
        // Unlocked meanwhile (a photo was taken): get out of the way.
        if (AppLock.isUnlocked || !AppLock.enabled) finish()
    }

    @androidx.compose.runtime.Composable
    private fun LockScreen() {
        val name = AppLock.displayName(intent.getStringExtra(EXTRA_PACKAGE)) ?: t("lock.thisApp")
        BackHandler { goHome() }
        Column(
            Modifier.fillMaxSize().background(Seeli.BG).systemBarsPadding().padding(horizontal = 32.dp, vertical = 24.dp),
            horizontalAlignment = Alignment.CenterHorizontally,
            verticalArrangement = Arrangement.Center,
        ) {
            EyeLogo(56.dp, closed = true)
            Gap(28.dp)
            Text(t("lock.shield.title"), style = ts(22, FontWeight.SemiBold, Seeli.Ink), textAlign = TextAlign.Center)
            Gap(12.dp)
            Text(tf("lock.shield.body", name, AppLock.minutes), style = ts(15, color = Seeli.Muted), textAlign = TextAlign.Center)
            Gap(36.dp)
            PrimaryButton(t("lock.takePhoto"), onClick = ::openCamera)
            Gap(18.dp)
            Text(t("lock.later"), style = ts(14, FontWeight.Medium, Seeli.Green), modifier = Modifier.tap { goHome() }.padding(8.dp))
        }
    }

    private fun openCamera() {
        startActivity(Intent(Intent.ACTION_VIEW, Uri.parse("seeli://camera"), this, MainActivity::class.java)
            .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK))
        finish()
    }

    private fun goHome() {
        startActivity(Intent(Intent.ACTION_MAIN).addCategory(Intent.CATEGORY_HOME).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK))
        finish()
    }

    companion object {
        const val EXTRA_PACKAGE = "package"
    }
}
