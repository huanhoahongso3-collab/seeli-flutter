package com.tunnaduong.seeli.ui

import android.net.Uri
import android.widget.VideoView
import androidx.compose.foundation.background
import androidx.compose.foundation.gestures.detectTapGestures
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.outlined.MotionPhotosOn
import androidx.compose.material3.Icon
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.compose.ui.viewinterop.AndroidView
import com.tunnaduong.seeli.core.t

/** Plays a Live Photo's short video (taken on an iPhone) once, filling its box. */
@Composable
fun LiveVideo(source: String, modifier: Modifier = Modifier, onFinished: (() -> Unit)? = null) {
    AndroidView(
        factory = { ctx ->
            VideoView(ctx).apply {
                setVideoURI(Uri.parse(source))
                setOnPreparedListener { it.isLooping = false; start() }
                setOnCompletionListener { onFinished?.invoke() }
                setOnErrorListener { _, _, _ -> true } // a codec the phone lacks: just keep the still
            }
        },
        onRelease = { it.stopPlayback() },
        modifier = modifier,
    )
}

/** The small "LIVE" mark on a Live Photo. */
@Composable
fun LiveBadge(modifier: Modifier = Modifier) {
    Row(
        modifier.clip(CircleShape).background(Color.Black.copy(alpha = 0.35f)).padding(horizontal = 8.dp, vertical = 4.dp),
        verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(4.dp),
    ) {
        Icon(Icons.Outlined.MotionPhotosOn, null, tint = Color.White, modifier = Modifier.size(12.dp))
        Text("LIVE", style = ts(10, FontWeight.SemiBold, Color.White))
    }
}

/**
 * Full-screen Live Photo: the video plays by itself once it opens, then settles back on
 * the still (like Photos). Tap LIVE to play it again.
 */
@Composable
fun LiveReplayButton(source: String) {
    var playing by remember(source) { mutableStateOf(true) }
    Box(Modifier.fillMaxSize()) {
        if (playing) LiveVideo(source, Modifier.fillMaxSize(), onFinished = { playing = false })
        Row(
            Modifier.align(Alignment.BottomCenter).padding(bottom = 110.dp).clip(CircleShape)
                .background(Color.Black.copy(alpha = if (playing) 0.2f else 0.35f))
                .tap(onClick = { playing = true })
                .padding(horizontal = 16.dp, vertical = 10.dp),
            verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(6.dp),
        ) {
            Icon(Icons.Outlined.MotionPhotosOn, null, tint = Color.White, modifier = Modifier.size(16.dp))
            Text(t("live.hold"), style = ts(13, FontWeight.SemiBold, Color.White))
        }
    }
}

/** Who a friend shared a post with, as the viewer reads it. */
@Composable
fun ShareTag(audience: com.tunnaduong.seeli.core.Audience, mine: Boolean = false) {
    val key = when (audience) {
        com.tunnaduong.seeli.core.Audience.ONLY_ME -> "share.mine.onlyMe"
        com.tunnaduong.seeli.core.Audience.CLOSE_FRIENDS -> if (mine) "share.mine.close" else "share.tag.close"
        com.tunnaduong.seeli.core.Audience.SELECTED -> if (mine) "share.mine.selected" else "share.tag.selected"
        else -> if (mine) "share.mine.circle" else "share.tag.circle"
    }
    val close = audience == com.tunnaduong.seeli.core.Audience.CLOSE_FRIENDS
    Text(
        t(key), style = ts(10, FontWeight.Medium, if (close) Seeli.Green else Seeli.Muted),
        modifier = Modifier.clip(CircleShape).background(Seeli.BG).padding(horizontal = 8.dp, vertical = 4.dp),
    )
}
