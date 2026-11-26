package dev.bloom.nativeui

import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.text.BasicTextField
import androidx.compose.material3.FilterChip
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Surface
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Modifier
import androidx.compose.ui.focus.FocusRequester
import androidx.compose.ui.focus.focusRequester
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.SolidColor
import androidx.compose.ui.text.AnnotatedString
import androidx.compose.ui.text.SpanStyle
import androidx.compose.ui.text.TextRange
import androidx.compose.ui.text.buildAnnotatedString
import androidx.compose.ui.text.font.FontStyle
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.input.TextFieldValue
import androidx.compose.ui.text.style.TextDecoration
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp

@Composable
internal fun bloomRichTextEditorView(
    node: BloomTreeNode,
    store: BloomTreeStore,
    modifier: Modifier = Modifier,
): Unit? {
    if (node.type != "richTextEditor") return null
    val runs = node.mapList("runs")
    val readOnly = node.bool("readOnly")
    val enabled = node.bool("enabled", true) && !LocalBloomDisabled.current
    val initialAnnotated = remember(runs) { buildRunsAnnotatedString(runs) }

    var boldActive by remember { mutableStateOf(false) }
    var italicActive by remember { mutableStateOf(false) }
    var underlineActive by remember { mutableStateOf(false) }
    var fieldValue by remember { mutableStateOf(TextFieldValue(initialAnnotated)) }
    var revision by remember { mutableIntStateOf(0) }
    val ack = store.acknowledged(node.id)

    LaunchedEffect(runs, ack) {
        if (ack >= revision) {
            val nextAnnotated = buildRunsAnnotatedString(runs)
            if (nextAnnotated.text != fieldValue.text) {
                fieldValue = TextFieldValue(
                    annotatedString = nextAnnotated,
                    selection = TextRange(
                        fieldValue.selection.start.coerceIn(0, nextAnnotated.length),
                        fieldValue.selection.end.coerceIn(0, nextAnnotated.length),
                    ),
                )
            }
        }
    }

    val focusRequester = remember { FocusRequester() }
    val focused = node.bool("focused")
    LaunchedEffect(focused) {
        if (focused) runCatching { focusRequester.requestFocus() }
    }

    Column(modifier = modifier.fillMaxWidth(), verticalArrangement = Arrangement.spacedBy(8.dp)) {
        if (!readOnly && enabled) {
            Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                FilterChip(
                    selected = boldActive,
                    onClick = { boldActive = !boldActive },
                    label = { Text("B", fontWeight = FontWeight.Bold) },
                )
                FilterChip(
                    selected = italicActive,
                    onClick = { italicActive = !italicActive },
                    label = { Text("I", fontStyle = FontStyle.Italic) },
                )
                FilterChip(
                    selected = underlineActive,
                    onClick = { underlineActive = !underlineActive },
                    label = { Text("U", textDecoration = TextDecoration.Underline) },
                )
            }
        }
        Surface(
            shape = RoundedCornerShape(14.dp),
            color = MaterialTheme.colorScheme.surfaceContainerLow,
            modifier = Modifier.fillMaxWidth(),
        ) {
            BasicTextField(
                value = fieldValue,
                onValueChange = { next ->
                    if (!readOnly) {
                        fieldValue = next
                        val outRuns = listOf(
                            mapOf(
                                "text" to next.text,
                                "bold" to boldActive,
                                "italic" to italicActive,
                                "underline" to underlineActive,
                            ),
                        )
                        revision = store.emitTreeEvent(node.id, "change", outRuns)
                        store.emitTreeEvent(
                            node.id,
                            "selection",
                            mapOf(
                                "ranges" to listOf(
                                    mapOf("start" to next.selection.start, "end" to next.selection.end),
                                ),
                            ),
                        )
                    }
                },
                readOnly = readOnly,
                enabled = enabled,
                textStyle = MaterialTheme.typography.bodyLarge.copy(color = MaterialTheme.colorScheme.onSurface),
                cursorBrush = SolidColor(MaterialTheme.colorScheme.primary),
                modifier = Modifier
                    .fillMaxWidth()
                    .padding(12.dp)
                    .focusRequester(focusRequester),
            )
        }
    }
    return Unit
}

private fun buildRunsAnnotatedString(runs: List<Map<String, Any?>>): AnnotatedString = buildAnnotatedString {
    for (run in runs) {
        val text = run["text"] as? String ?: continue
        val bold = run["bold"] == true
        val italic = run["italic"] == true
        val underline = run["underline"] == true
        val strikethrough = run["strikethrough"] == true
        val fontSize = (run["fontSize"] as? Number)?.toFloat()
        val color = BloomNativeRichTextHelper.colorFromNumber(run["color"])
        val bg = BloomNativeRichTextHelper.colorFromNumber(run["backgroundColor"])
        val decorations = buildList {
            if (underline) add(TextDecoration.Underline)
            if (strikethrough) add(TextDecoration.LineThrough)
        }
        pushStyle(
            SpanStyle(
                color = color ?: Color.Unspecified,
                background = bg ?: Color.Unspecified,
                fontWeight = if (bold) FontWeight.Bold else null,
                fontStyle = if (italic) FontStyle.Italic else null,
                fontSize = if (fontSize != null && fontSize > 0) fontSize.sp else androidx.compose.ui.unit.TextUnit.Unspecified,
                textDecoration = if (decorations.isNotEmpty()) TextDecoration.combine(decorations) else null,
            ),
        )
        append(text)
        pop()
    }
}
