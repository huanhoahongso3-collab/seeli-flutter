package com.tunnaduong.seeli.ui.screens

import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.navigationBarsPadding
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.outlined.CheckCircle
import androidx.compose.material.icons.outlined.RadioButtonUnchecked
import androidx.compose.material3.Icon
import androidx.compose.material3.OutlinedTextField
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.mutableStateMapOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import com.tunnaduong.seeli.core.ApiClient
import com.tunnaduong.seeli.ui.EyeLogo
import com.tunnaduong.seeli.ui.PrimaryButton
import com.tunnaduong.seeli.ui.Seeli
import com.tunnaduong.seeli.ui.ts
import kotlinx.coroutines.launch
import kotlinx.serialization.Serializable

/** Experiment survey at day 3 / 14 / 30. Questions come from GET survey/due. */
@Serializable
data class SurveyOption(val value: String, val label: String)

@Serializable
data class SurveyQuestion(
    val id: String,
    val type: String,
    val prompt: String,
    val options: List<SurveyOption>? = null,
    val min: Int? = null,
    val max: Int? = null,
    val low: String? = null,
    val high: String? = null,
)

@Serializable
data class SurveyDue(val milestone: Int? = null, val questions: List<SurveyQuestion>? = null)

@Composable
fun SurveySheet(milestone: Int, questions: List<SurveyQuestion>, onDone: () -> Unit) {
    val answers = remember { mutableStateMapOf<String, Any>() }
    var sending by remember { mutableStateOf(false) }
    var error by remember { mutableStateOf<String?>(null) }
    val scope = rememberCoroutineScope()
    // Scale and choice questions need an answer; text and multi-select may be left empty.
    val complete = questions.all { q -> q.type == "text" || q.type == "multi" || answers.containsKey(q.id) }

    Column(Modifier.fillMaxWidth().navigationBarsPadding()) {
        Column(
            Modifier.weight(1f, fill = false).verticalScroll(rememberScrollState()).padding(horizontal = 24.dp),
            verticalArrangement = Arrangement.spacedBy(26.dp),
        ) {
            Column(Modifier.padding(top = 8.dp), verticalArrangement = Arrangement.spacedBy(8.dp)) {
                EyeLogo(28.dp, color = Seeli.Green)
                Text("Khảo sát $milestone ngày", style = ts(26, FontWeight.SemiBold, Seeli.Ink))
                Text(
                    "Giúp chúng mình hiểu SEELI đang thay đổi cách bạn nhìn thế giới như thế nào. Không có đáp án đúng hay sai.",
                    style = ts(14, color = Seeli.Muted),
                )
            }
            questions.forEachIndexed { index, q ->
                Column(verticalArrangement = Arrangement.spacedBy(12.dp)) {
                    Text("${index + 1}. ${q.prompt}", style = ts(15, FontWeight.SemiBold, Seeli.Ink))
                    when (q.type) {
                        "scale" -> ScaleInput(q, answers[q.id] as? Int) { answers[q.id] = it }
                        "choice" -> q.options.orEmpty().forEach { o ->
                            SurveyOptionRow(o.label, answers[q.id] == o.value) { answers[q.id] = o.value }
                        }
                        "multi" -> {
                            val current = (answers[q.id] as? List<*>)?.map { it.toString() }.orEmpty()
                            q.options.orEmpty().forEach { o ->
                                SurveyOptionRow(o.label, current.contains(o.value)) {
                                    val next = if (current.contains(o.value)) current - o.value else current + o.value
                                    answers[q.id] = next
                                }
                            }
                        }
                        else -> {
                            OutlinedTextField(
                                value = (answers[q.id] as? String) ?: "",
                                onValueChange = { answers[q.id] = it.take(1000) },
                                placeholder = { Text("Viết ở đây (không bắt buộc)") },
                                minLines = 3,
                                modifier = Modifier.fillMaxWidth(),
                            )
                        }
                    }
                }
            }
            error?.let { Text(it, style = ts(13, color = Seeli.Ink)) }
            Spacer(Modifier.height(4.dp))
        }
        PrimaryButton(
            if (sending) "Đang gửi…" else "Gửi",
            modifier = Modifier.padding(horizontal = 24.dp, vertical = 16.dp),
            enabled = complete && !sending,
            onClick = {
            sending = true
            error = null
            val body = questions.associate { q ->
                q.id to (answers[q.id] ?: if (q.type == "multi") emptyList<String>() else "")
            }
            scope.launch {
                try {
                    ApiClient.send("POST", "survey/$milestone", mapOf("answers" to body))
                    onDone()
                } catch (_: Throwable) {
                    error = "Chưa gửi được. Bạn thử lại sau nhé."
                } finally {
                    sending = false
                }
            }
            },
        )
    }
}

@Composable
private fun ScaleInput(q: SurveyQuestion, selected: Int?, onSelect: (Int) -> Unit) {
    val lo = q.min ?: 1
    val hi = q.max ?: 5
    Column(verticalArrangement = Arrangement.spacedBy(6.dp)) {
        Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
            for (n in lo..hi) {
                val on = selected == n
                Box(
                    Modifier.weight(1f).height(44.dp).clip(RoundedCornerShape(10.dp))
                        .background(if (on) Seeli.Green else Seeli.Card)
                        .clickable { onSelect(n) },
                    contentAlignment = Alignment.Center,
                ) {
                    Text("$n", style = ts(16, FontWeight.Medium, if (on) Seeli.BG else Seeli.Ink))
                }
            }
        }
        Row {
            Text(q.low.orEmpty(), style = ts(12, color = Seeli.Muted), modifier = Modifier.weight(1f))
            Text(q.high.orEmpty(), style = ts(12, color = Seeli.Muted))
        }
    }
}

@Composable
private fun SurveyOptionRow(label: String, selected: Boolean, onClick: () -> Unit) {
    Row(
        Modifier.fillMaxWidth().clip(RoundedCornerShape(10.dp)).background(Seeli.Card)
            .clickable(onClick = onClick).padding(12.dp),
        horizontalArrangement = Arrangement.spacedBy(12.dp),
        verticalAlignment = Alignment.Top,
    ) {
        Icon(
            if (selected) Icons.Outlined.CheckCircle else Icons.Outlined.RadioButtonUnchecked,
            null,
            tint = if (selected) Seeli.Green else Seeli.Muted,
        )
        Text(label, style = ts(15, color = Seeli.Ink), modifier = Modifier.weight(1f))
    }
}
