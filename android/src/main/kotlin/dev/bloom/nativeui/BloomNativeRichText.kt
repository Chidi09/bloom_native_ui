package dev.bloom.nativeui

import androidx.compose.ui.graphics.Color
import androidx.compose.ui.text.AnnotatedString
import androidx.compose.ui.text.LinkAnnotation
import androidx.compose.ui.text.SpanStyle
import androidx.compose.ui.text.TextLinkStyles
import androidx.compose.ui.text.buildAnnotatedString
import androidx.compose.ui.text.font.FontFamily
import androidx.compose.ui.text.font.FontStyle
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextDecoration
import androidx.compose.ui.unit.sp

internal object BloomNativeRichTextHelper {
    fun buildAnnotatedString(
        props: Map<String, Any?>,
        defaultStyle: String = "body",
        linkColor: Color = Color(0xFF0A84FF),
    ): AnnotatedString? {
        val rawSpans = props["spans"] as? List<*>
        if (rawSpans != null) {
            return buildAnnotatedString {
                for (rawSpan in rawSpans) {
                    val map = rawSpan.asStringKeyMapOrNull() ?: continue
                    appendSpan(map, inheritedStyle = SpanStyle(), linkColor = linkColor)
                }
            }
        }
        val markdown = props["markdown"] as? String
        if (markdown != null) {
            return parseSimpleMarkdown(markdown, linkColor = linkColor)
        }
        return null
    }

    private fun AnnotatedString.Builder.appendSpan(
        map: Map<String, Any?>,
        inheritedStyle: SpanStyle,
        linkColor: Color,
    ) {
        val text = map["text"] as? String
        val bold = map["bold"] as? Boolean
        val italic = map["italic"] as? Boolean
        val underline = map["underline"] as? Boolean
        val strikethrough = map["strikethrough"] as? Boolean
        val color = colorFromNumber(map["color"])
        val background = colorFromNumber(map["backgroundColor"])
        val link = map["link"] as? String

        val decorations = buildList {
            if (underline == true) add(TextDecoration.Underline)
            if (strikethrough == true) add(TextDecoration.LineThrough)
        }
        val mergedDecoration = when {
            decorations.isNotEmpty() -> TextDecoration.combine(decorations)
            else -> inheritedStyle.textDecoration
        }

        val spanStyle = inheritedStyle.merge(
            SpanStyle(
                color = color ?: if (link != null) linkColor else inheritedStyle.color,
                background = background ?: inheritedStyle.background,
                fontWeight = when (bold) {
                    true -> FontWeight.Bold
                    false -> FontWeight.Normal
                    null -> inheritedStyle.fontWeight
                },
                fontStyle = when (italic) {
                    true -> FontStyle.Italic
                    false -> FontStyle.Normal
                    null -> inheritedStyle.fontStyle
                },
                textDecoration = mergedDecoration,
            ),
        )

        val start = length
        if (!text.isNullOrEmpty()) {
            pushStyle(spanStyle)
            append(text)
            pop()
        }
        val children = map["children"] as? List<*>
        if (children != null) {
            for (child in children) {
                val childMap = child.asStringKeyMapOrNull() ?: continue
                appendSpan(childMap, inheritedStyle = spanStyle, linkColor = linkColor)
            }
        }
        val end = length
        if (!link.isNullOrEmpty() && end > start) {
            addLink(
                LinkAnnotation.Url(
                    url = link,
                    styles = TextLinkStyles(
                        style = SpanStyle(
                            color = linkColor,
                            textDecoration = TextDecoration.Underline,
                        ),
                    ),
                ),
                start = start,
                end = end,
            )
        }
    }

    private fun parseSimpleMarkdown(markdown: String, linkColor: Color): AnnotatedString {
        return buildAnnotatedString {
            var i = 0
            while (i < markdown.length) {
                when {
                    markdown.startsWith("**", i) -> {
                        val end = markdown.indexOf("**", i + 2)
                        if (end > i + 2) {
                            pushStyle(SpanStyle(fontWeight = FontWeight.Bold))
                            append(markdown.substring(i + 2, end))
                            pop()
                            i = end + 2
                        } else {
                            append(markdown[i])
                            i++
                        }
                    }
                    markdown[i] == '*' -> {
                        val end = markdown.indexOf('*', i + 1)
                        if (end > i + 1) {
                            pushStyle(SpanStyle(fontStyle = FontStyle.Italic))
                            append(markdown.substring(i + 1, end))
                            pop()
                            i = end + 1
                        } else {
                            append(markdown[i])
                            i++
                        }
                    }
                    markdown[i] == '`' -> {
                        val end = markdown.indexOf('`', i + 1)
                        if (end > i + 1) {
                            pushStyle(
                                SpanStyle(
                                    fontFamily = FontFamily.Monospace,
                                    fontSize = 14.sp,
                                    background = Color.Gray.copy(alpha = 0.15f),
                                ),
                            )
                            append(markdown.substring(i + 1, end))
                            pop()
                            i = end + 1
                        } else {
                            append(markdown[i])
                            i++
                        }
                    }
                    markdown[i] == '[' -> {
                        val closeBracket = markdown.indexOf(']', i + 1)
                        if (closeBracket > i + 1 &&
                            closeBracket + 1 < markdown.length &&
                            markdown[closeBracket + 1] == '('
                        ) {
                            val closeParen = markdown.indexOf(')', closeBracket + 2)
                            if (closeParen > closeBracket + 2) {
                                val label = markdown.substring(i + 1, closeBracket)
                                val url = markdown.substring(closeBracket + 2, closeParen)
                                val start = length
                                append(label)
                                addLink(
                                    LinkAnnotation.Url(
                                        url = url,
                                        styles = TextLinkStyles(
                                            style = SpanStyle(
                                                color = linkColor,
                                                textDecoration = TextDecoration.Underline,
                                            ),
                                        ),
                                    ),
                                    start = start,
                                    end = length,
                                )
                                i = closeParen + 1
                            } else {
                                append(markdown[i])
                                i++
                            }
                        } else {
                            append(markdown[i])
                            i++
                        }
                    }
                    else -> {
                        append(markdown[i])
                        i++
                    }
                }
            }
        }
    }

    internal fun colorFromNumber(raw: Any?): Color? {
        val argb = when (raw) {
            is Int -> raw.toLong() and 0xFFFFFFFFL
            is Long -> raw and 0xFFFFFFFFL
            else -> return null
        }
        return Color(argb.toInt())
    }
}
