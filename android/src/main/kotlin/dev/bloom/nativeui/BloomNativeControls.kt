package dev.bloom.nativeui

import androidx.compose.animation.core.animateFloatAsState
import androidx.compose.foundation.BorderStroke
import androidx.compose.foundation.clickable
import androidx.compose.foundation.interaction.MutableInteractionSource
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.text.KeyboardActions
import androidx.compose.foundation.text.KeyboardOptions
import androidx.compose.foundation.text.selection.SelectionContainer
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.rounded.Add
import androidx.compose.material.icons.rounded.Clear
import androidx.compose.material.icons.rounded.DateRange
import androidx.compose.material.icons.rounded.KeyboardArrowDown
import androidx.compose.material3.Button
import androidx.compose.material3.ButtonDefaults
import androidx.compose.material3.ContainedLoadingIndicator
import androidx.compose.material3.DatePicker
import androidx.compose.material3.DatePickerDialog
import androidx.compose.material3.DateRangePicker
import androidx.compose.material3.DropdownMenu
import androidx.compose.material3.DropdownMenuItem
import androidx.compose.material3.ElevatedButton
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.ExperimentalMaterial3ExpressiveApi
import androidx.compose.material3.FilledTonalButton
import androidx.compose.material3.FilledTonalIconButton
import androidx.compose.material3.FilledTonalToggleButton
import androidx.compose.material3.HorizontalDivider
import androidx.compose.material3.Icon
import androidx.compose.material3.LinearWavyProgressIndicator
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.OutlinedButton
import androidx.compose.material3.OutlinedTextField
import androidx.compose.material3.SegmentedButton
import androidx.compose.material3.SegmentedButtonDefaults
import androidx.compose.material3.SingleChoiceSegmentedButtonRow
import androidx.compose.material3.Slider
import androidx.compose.material3.Switch
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.material3.rememberDatePickerState
import androidx.compose.material3.rememberDateRangePickerState
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableDoubleStateOf
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.mutableLongStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.focus.FocusRequester
import androidx.compose.ui.focus.focusRequester
import androidx.compose.ui.focus.onFocusChanged
import androidx.compose.ui.graphics.Shape
import androidx.compose.ui.platform.LocalView
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.text.input.ImeAction
import androidx.compose.ui.text.input.KeyboardCapitalization
import androidx.compose.ui.text.input.KeyboardType
import androidx.compose.ui.text.input.PasswordVisualTransformation
import androidx.compose.ui.text.input.VisualTransformation
import androidx.compose.ui.unit.dp
import java.text.DateFormat
import java.util.Date
import java.util.TimeZone
import kotlin.math.roundToInt

@Composable
internal fun bloomControlView(
    node: BloomTreeNode,
    store: BloomTreeStore,
    modifier: Modifier = Modifier,
): Unit? = when (node.type) {
    "button" -> BloomControlButton(node, store, modifier)
    "toggle" -> BloomControlToggle(node, store, modifier)
    "slider" -> BloomControlSlider(node, store, modifier)
    "stepper" -> BloomControlStepper(node, store, modifier)
    "textField" -> BloomControlTextField(node, store, modifier, multiline = false)
    "textEditor" -> BloomControlTextField(node, store, modifier, multiline = true)
    "nativeTextView" -> BloomNativeTextViewControl(node, store, modifier)
    "picker" -> BloomControlPicker(node, store, modifier)
    "datePicker" -> BloomControlDatePicker(node, store, modifier)
    "multiDatePicker" -> BloomControlMultiDatePicker(node, store, modifier)
    "progress" -> BloomControlProgress(node, modifier)
    "menu" -> BloomControlMenu(node, store, modifier)
    else -> null
}

@OptIn(ExperimentalMaterial3ExpressiveApi::class)
@Composable
private fun BloomControlButton(
    node: BloomTreeNode,
    store: BloomTreeStore,
    modifier: Modifier,
) {
    val enabled = node.bool("enabled", true) && !LocalBloomDisabled.current
    val role = node.string("role", "normal")
    val style = node.string("style", "glass")
    val sizing = node.string("sizing", "automatic")
    val view = LocalView.current
    val interactionSource = remember { MutableInteractionSource() }
    val onClick = {
        when {
            role == "destructive" -> BloomHaptics.reject(view)
            style in setOf("prominent", "borderedProminent", "glassProminent") -> BloomHaptics.confirm(view)
            else -> BloomHaptics.tap(view)
        }
        store.emitTreeEvent(node.id, "press", null)
        Unit
    }
    val shape: Shape = when (node.string("shape")) {
        "circle" -> CircleShape
        "roundedRectangle" -> RoundedCornerShape(12.dp)
        else -> ButtonDefaults.shape
    }
    val shapes = ButtonDefaults.shapes(
        shape = shape,
        pressedShape = ButtonDefaults.pressedShape,
    )
    val padding = when (node.string("size", "regular")) {
        "mini" -> PaddingValues(horizontal = 10.dp, vertical = 4.dp)
        "small" -> PaddingValues(horizontal = 12.dp, vertical = 6.dp)
        "large", "extraLarge" -> PaddingValues(horizontal = 24.dp, vertical = 14.dp)
        else -> ButtonDefaults.ContentPadding
    }
    val sizedModifier = (if (sizing == "flexible") modifier.fillMaxWidth() else modifier)
        .bloomPressScale(interactionSource = interactionSource, enabled = enabled)

    val content: @Composable () -> Unit = {
        if (node.slotIds.containsKey("label")) {
            BloomTreeSlot(node, "label", store)
        } else {
            val icon = BloomIconMapper.resolve(node.nullableString("icon"))
            Row(
                horizontalArrangement = Arrangement.spacedBy(6.dp),
                verticalAlignment = Alignment.CenterVertically,
            ) {
                if (icon != null) Icon(icon, contentDescription = null, modifier = Modifier.size(18.dp))
                Text(node.string("label"))
            }
        }
    }

    if (role == "destructive") {
        Button(
            onClick = onClick,
            enabled = enabled,
            shapes = shapes,
            contentPadding = padding,
            interactionSource = interactionSource,
            colors = ButtonDefaults.buttonColors(
                containerColor = MaterialTheme.colorScheme.error,
                contentColor = MaterialTheme.colorScheme.onError,
            ),
            modifier = sizedModifier,
            content = { content() },
        )
        return
    }

    when (style) {
        "prominent", "borderedProminent", "glassProminent" -> Button(
            onClick = onClick,
            enabled = enabled,
            shapes = shapes,
            contentPadding = padding,
            interactionSource = interactionSource,
            modifier = sizedModifier,
            content = { content() },
        )
        "plain", "automatic" -> TextButton(
            onClick = onClick,
            enabled = enabled,
            shapes = shapes,
            contentPadding = padding,
            interactionSource = interactionSource,
            modifier = sizedModifier,
            content = { content() },
        )
        "bordered" -> OutlinedButton(
            onClick = onClick,
            enabled = enabled,
            shapes = shapes,
            contentPadding = padding,
            interactionSource = interactionSource,
            border = BorderStroke(1.dp, MaterialTheme.colorScheme.outline),
            modifier = sizedModifier,
            content = { content() },
        )
        "glass" -> ElevatedButton(
            onClick = onClick,
            enabled = enabled,
            shapes = shapes,
            contentPadding = padding,
            interactionSource = interactionSource,
            modifier = sizedModifier,
            content = { content() },
        )
        else -> FilledTonalButton(
            onClick = onClick,
            enabled = enabled,
            shapes = shapes,
            contentPadding = padding,
            interactionSource = interactionSource,
            modifier = sizedModifier,
            content = { content() },
        )
    }
}

@OptIn(ExperimentalMaterial3ExpressiveApi::class)
@Composable
private fun BloomControlToggle(
    node: BloomTreeNode,
    store: BloomTreeStore,
    modifier: Modifier,
) {
    val enabled = node.bool("enabled", true) && !LocalBloomDisabled.current
    val propValue = node.bool("value")
    var localValue by remember { mutableStateOf(propValue) }
    var revision by remember { mutableIntStateOf(0) }
    val ack = store.acknowledged(node.id)
    LaunchedEffect(propValue, ack) {
        if (ack >= revision) localValue = propValue
    }
    val view = LocalView.current

    if (node.string("style") == "button") {
        val interactionSource = remember { MutableInteractionSource() }
        FilledTonalToggleButton(
            checked = localValue,
            onCheckedChange = { next ->
                BloomHaptics.toggle(view, next)
                localValue = next
                revision = store.emitTreeEvent(node.id, "change", next)
            },
            enabled = enabled,
            interactionSource = interactionSource,
            modifier = modifier.bloomPressScale(interactionSource = interactionSource, enabled = enabled),
        ) {
            Text(node.string("label"))
        }
    } else {
        Row(
            modifier = modifier
                .fillMaxWidth()
                .clip(RoundedCornerShape(12.dp))
                .clickable(enabled = enabled, role = Role.Switch) {
                    val next = !localValue
                    BloomHaptics.toggle(view, next)
                    localValue = next
                    revision = store.emitTreeEvent(node.id, "change", next)
                }
                .padding(vertical = 2.dp),
            verticalAlignment = Alignment.CenterVertically,
            horizontalArrangement = Arrangement.SpaceBetween,
        ) {
            Text(node.string("label"), style = MaterialTheme.typography.bodyLarge)
            Switch(
                checked = localValue,
                enabled = enabled,
                onCheckedChange = null,
            )
        }
    }
}

@Composable
private fun BloomControlSlider(
    node: BloomTreeNode,
    store: BloomTreeStore,
    modifier: Modifier,
) {
    val enabled = node.bool("enabled", true) && !LocalBloomDisabled.current
    val min = node.double("min", 0.0).toFloat()
    val max = node.double("max", 1.0).toFloat().coerceAtLeast(min + 0.0001f)
    val propValue = node.double("value", min.toDouble()).toFloat().coerceIn(min, max)
    var localValue by remember { mutableDoubleStateOf(propValue.toDouble()) }
    var revision by remember { mutableIntStateOf(0) }
    var isDragging by remember { mutableStateOf(false) }
    var lastBucket by remember { mutableIntStateOf(-1) }
    var lastEmitTimeMs by remember { mutableLongStateOf(0L) }
    val ack = store.acknowledged(node.id)
    LaunchedEffect(propValue, ack) {
        if (ack >= revision) localValue = propValue.toDouble()
    }
    val view = LocalView.current

    val step = (node.props["step"] as? Number)?.toFloat()
    val steps = if (step != null && step > 0f) {
        (((max - min) / step).roundToInt() - 1).coerceAtLeast(0)
    } else {
        0
    }

    Column(modifier = modifier.fillMaxWidth()) {
        val label = node.string("label")
        if (label.isNotEmpty()) {
            Text(label, style = MaterialTheme.typography.labelMedium)
        }
        Slider(
            value = localValue.toFloat().coerceIn(min, max),
            onValueChange = { next ->
                if (!isDragging) {
                    isDragging = true
                    store.emitTreeEvent(node.id, "editing", true)
                }
                val bucket = if (steps > 0) {
                    (((next - min) / (max - min)) * (steps + 1)).roundToInt()
                } else {
                    (((next - min) / (max - min)) * 20f).roundToInt()
                }
                if (bucket != lastBucket || next <= min || next >= max) {
                    if (lastBucket != -1) BloomHaptics.frequentTick(view)
                    lastBucket = bucket
                }
                localValue = next.toDouble()
                val now = android.os.SystemClock.uptimeMillis()
                if (now - lastEmitTimeMs >= 16L || next <= min || next >= max) {
                    lastEmitTimeMs = now
                    revision = store.emitTreeEvent(node.id, "change", next.toDouble())
                }
            },
            onValueChangeFinished = {
                isDragging = false
                lastBucket = -1
                revision = store.emitTreeEvent(node.id, "change", localValue)
                store.emitTreeEvent(node.id, "editing", false)
            },
            valueRange = min..max,
            steps = steps,
            enabled = enabled,
            modifier = Modifier.fillMaxWidth(),
        )
    }
}

@Composable
private fun BloomControlStepper(
    node: BloomTreeNode,
    store: BloomTreeStore,
    modifier: Modifier,
) {
    val enabled = node.bool("enabled", true) && !LocalBloomDisabled.current
    val min = node.double("min", 0.0)
    val max = node.double("max", 100.0)
    val step = node.double("step", 1.0)
    val propValue = node.double("value", min).coerceIn(min, max)
    var localValue by remember { mutableDoubleStateOf(propValue) }
    var revision by remember { mutableIntStateOf(0) }
    val ack = store.acknowledged(node.id)
    LaunchedEffect(propValue, ack) {
        if (ack >= revision) localValue = propValue
    }
    val view = LocalView.current
    val decInteraction = remember { MutableInteractionSource() }
    val incInteraction = remember { MutableInteractionSource() }

    Row(
        modifier = modifier.fillMaxWidth(),
        verticalAlignment = Alignment.CenterVertically,
        horizontalArrangement = Arrangement.SpaceBetween,
    ) {
        Text(node.string("label"), style = MaterialTheme.typography.bodyLarge)
        Row(
            verticalAlignment = Alignment.CenterVertically,
            horizontalArrangement = Arrangement.spacedBy(8.dp),
        ) {
            FilledTonalIconButton(
                onClick = {
                    val next = (localValue - step).coerceIn(min, max)
                    BloomHaptics.tick(view)
                    localValue = next
                    revision = store.emitTreeEvent(node.id, "change", next)
                },
                enabled = enabled && localValue > min,
                interactionSource = decInteraction,
                modifier = Modifier.bloomPressScale(decInteraction, enabled && localValue > min),
            ) {
                Icon(Icons.Rounded.Clear, contentDescription = "Decrement")
            }
            FilledTonalIconButton(
                onClick = {
                    val next = (localValue + step).coerceIn(min, max)
                    BloomHaptics.tick(view)
                    localValue = next
                    revision = store.emitTreeEvent(node.id, "change", next)
                },
                enabled = enabled && localValue < max,
                interactionSource = incInteraction,
                modifier = Modifier.bloomPressScale(incInteraction, enabled && localValue < max),
            ) {
                Icon(Icons.Rounded.Add, contentDescription = "Increment")
            }
        }
    }
}

@Composable
private fun BloomControlTextField(
    node: BloomTreeNode,
    store: BloomTreeStore,
    modifier: Modifier,
    multiline: Boolean,
) {
    val enabled = node.bool("enabled", true) && !LocalBloomDisabled.current
    val readOnly = node.bool("readOnly")
    val propValue = node.string("value")
    var localText by remember { mutableStateOf(propValue) }
    var revision by remember { mutableIntStateOf(0) }
    val ack = store.acknowledged(node.id)
    LaunchedEffect(propValue, ack) {
        if (ack >= revision) localText = propValue
    }

    val focusRequester = remember { FocusRequester() }
    val requestedFocus = node.bool("focused")
    LaunchedEffect(requestedFocus) {
        if (requestedFocus) {
            runCatching { focusRequester.requestFocus() }
        }
    }

    val keyboardType = when (node.string("keyboard")) {
        "email" -> KeyboardType.Email
        "url" -> KeyboardType.Uri
        "number" -> KeyboardType.Number
        "decimal" -> KeyboardType.Decimal
        "phone" -> KeyboardType.Phone
        else -> if (node.bool("secure")) KeyboardType.Password else KeyboardType.Text
    }
    val capitalization = when (node.string("capitalization", "sentences")) {
        "none" -> KeyboardCapitalization.None
        "words" -> KeyboardCapitalization.Words
        "characters" -> KeyboardCapitalization.Characters
        else -> KeyboardCapitalization.Sentences
    }
    val imeAction = if (multiline) {
        ImeAction.Default
    } else when (node.string("submitLabel", "done")) {
        "go" -> ImeAction.Go
        "send" -> ImeAction.Send
        "search" -> ImeAction.Search
        "next" -> ImeAction.Next
        else -> ImeAction.Done
    }

    OutlinedTextField(
        value = localText,
        onValueChange = { next ->
            if (!readOnly) {
                localText = next
                revision = store.emitTreeEvent(node.id, "change", next)
            }
        },
        placeholder = {
            val ph = node.string("placeholder")
            if (ph.isNotEmpty()) Text(ph)
        },
        enabled = enabled,
        readOnly = readOnly,
        singleLine = !multiline && node.string("axis") != "vertical",
        minLines = if (multiline) 4 else 1,
        visualTransformation = if (node.bool("secure")) PasswordVisualTransformation() else VisualTransformation.None,
        keyboardOptions = KeyboardOptions(
            keyboardType = keyboardType,
            capitalization = capitalization,
            autoCorrectEnabled = node.bool("autocorrect", true),
            imeAction = imeAction,
        ),
        keyboardActions = KeyboardActions(
            onAny = { store.emitTreeEvent(node.id, "submit", localText) },
        ),
        modifier = modifier
            .fillMaxWidth()
            .focusRequester(focusRequester)
            .onFocusChanged { focusState ->
                store.emitTreeEvent(node.id, "focus", focusState.isFocused)
            },
    )
}

@Composable
private fun BloomNativeTextViewControl(
    node: BloomTreeNode,
    store: BloomTreeStore,
    modifier: Modifier,
) {
    if (node.bool("editable")) {
        BloomControlTextField(node, store, modifier, multiline = true)
        return
    }
    val style = bloomTextStyle(node.string("style", "body"))
    val rich = BloomNativeRichTextHelper.buildAnnotatedString(
        props = node.props,
        defaultStyle = node.string("style", "body"),
        linkColor = MaterialTheme.colorScheme.primary,
    )
    val content: @Composable () -> Unit = {
        if (rich != null) {
            Text(text = rich, style = style, modifier = modifier)
        } else {
            Text(text = node.string("value"), style = style, modifier = modifier)
        }
    }
    if (node.bool("selectable", true)) {
        SelectionContainer { content() }
    } else {
        content()
    }
}

@Composable
private fun BloomControlPicker(
    node: BloomTreeNode,
    store: BloomTreeStore,
    modifier: Modifier,
) {
    val enabled = node.bool("enabled", true) && !LocalBloomDisabled.current
    val options = node.stringList("options")
    val propIdx = node.int("value", 0).coerceIn(0, (options.size - 1).coerceAtLeast(0))
    var localIdx by remember { mutableIntStateOf(propIdx) }
    var revision by remember { mutableIntStateOf(0) }
    val ack = store.acknowledged(node.id)
    LaunchedEffect(propIdx, ack) {
        if (ack >= revision) localIdx = propIdx
    }

    val view = LocalView.current
    if (node.string("style") == "segmented") {
        SingleChoiceSegmentedButtonRow(modifier = modifier.fillMaxWidth()) {
            options.forEachIndexed { index, option ->
                SegmentedButton(
                    selected = localIdx == index,
                    onClick = {
                        BloomHaptics.tick(view)
                        localIdx = index
                        revision = store.emitTreeEvent(node.id, "select", index)
                    },
                    enabled = enabled,
                    shape = SegmentedButtonDefaults.itemShape(index, options.size),
                ) {
                    Text(option)
                }
            }
        }
    } else {
        var expanded by remember { mutableStateOf(false) }
        Box(modifier = modifier) {
            OutlinedButton(
                onClick = { if (enabled) expanded = true },
                enabled = enabled,
            ) {
                Text(
                    buildString {
                        val label = node.string("label")
                        if (label.isNotEmpty()) append("$label: ")
                        append(options.getOrElse(localIdx) { "" })
                    },
                )
                Spacer(Modifier.width(4.dp))
                Icon(Icons.Rounded.KeyboardArrowDown, contentDescription = null)
            }
            DropdownMenu(expanded = expanded, onDismissRequest = { expanded = false }) {
                options.forEachIndexed { index, option ->
                    DropdownMenuItem(
                        text = { Text(option) },
                        onClick = {
                            expanded = false
                            BloomHaptics.tick(view)
                            localIdx = index
                            revision = store.emitTreeEvent(node.id, "select", index)
                        },
                    )
                }
            }
        }
    }
}

@OptIn(ExperimentalMaterial3Api::class)
@Composable
private fun BloomControlDatePicker(
    node: BloomTreeNode,
    store: BloomTreeStore,
    modifier: Modifier,
) {
    val enabled = node.bool("enabled", true) && !LocalBloomDisabled.current
    val propMillis = (node.props["value"] as? Number)?.toLong() ?: System.currentTimeMillis()
    var localMillis by remember { mutableLongStateOf(propMillis) }
    var showDialog by remember { mutableStateOf(false) }
    val formatter = remember {
        DateFormat.getDateInstance(DateFormat.MEDIUM).apply {
            timeZone = TimeZone.getTimeZone("UTC")
        }
    }

    Row(
        modifier = modifier.fillMaxWidth(),
        verticalAlignment = Alignment.CenterVertically,
        horizontalArrangement = Arrangement.SpaceBetween,
    ) {
        Text(node.string("label"), style = MaterialTheme.typography.bodyLarge)
        FilledTonalButton(
            onClick = { if (enabled) showDialog = true },
            enabled = enabled,
        ) {
            Icon(Icons.Rounded.DateRange, contentDescription = null, modifier = Modifier.size(16.dp))
            Spacer(Modifier.width(6.dp))
            Text(formatter.format(Date(localMillis)))
        }
    }

    if (showDialog) {
        val state = rememberDatePickerState(initialSelectedDateMillis = localMillis)
        DatePickerDialog(
            onDismissRequest = { showDialog = false },
            confirmButton = {
                TextButton(
                    onClick = {
                        state.selectedDateMillis?.let {
                            localMillis = it
                            store.emitTreeEvent(node.id, "change", it.toDouble())
                        }
                        showDialog = false
                    },
                ) { Text("OK") }
            },
            dismissButton = {
                TextButton(onClick = { showDialog = false }) { Text("Cancel") }
            },
        ) {
            DatePicker(state = state)
        }
    }
}

@OptIn(ExperimentalMaterial3Api::class)
@Composable
private fun BloomControlMultiDatePicker(
    node: BloomTreeNode,
    store: BloomTreeStore,
    modifier: Modifier,
) {
    val enabled = node.bool("enabled", true) && !LocalBloomDisabled.current
    var showDialog by remember { mutableStateOf(false) }
    val selectedDates = (node.props["dates"] as? List<*>)?.filterIsInstance<Number>() ?: emptyList()

    Row(
        modifier = modifier.fillMaxWidth(),
        verticalAlignment = Alignment.CenterVertically,
        horizontalArrangement = Arrangement.SpaceBetween,
    ) {
        Text(node.string("label"), style = MaterialTheme.typography.bodyLarge)
        FilledTonalButton(
            onClick = { if (enabled) showDialog = true },
            enabled = enabled,
        ) {
            Text("${selectedDates.size} selected")
        }
    }

    if (showDialog) {
        val state = rememberDateRangePickerState()
        DatePickerDialog(
            onDismissRequest = { showDialog = false },
            confirmButton = {
                TextButton(
                    onClick = {
                        val result = listOfNotNull(
                            state.selectedStartDateMillis?.toDouble(),
                            state.selectedEndDateMillis?.toDouble(),
                        )
                        store.emitTreeEvent(node.id, "change", result)
                        showDialog = false
                    },
                ) { Text("OK") }
            },
            dismissButton = {
                TextButton(onClick = { showDialog = false }) { Text("Cancel") }
            },
        ) {
            DateRangePicker(state = state)
        }
    }
}

@OptIn(ExperimentalMaterial3ExpressiveApi::class)
@Composable
private fun BloomControlProgress(node: BloomTreeNode, modifier: Modifier) {
    val label = node.nullableString("label")
    val value = (node.props["value"] as? Number)?.toFloat()
    val reduceMotion = LocalBloomReduceMotion.current
    Column(modifier = modifier, verticalArrangement = Arrangement.spacedBy(8.dp)) {
        if (!label.isNullOrEmpty()) {
            Text(label, style = MaterialTheme.typography.labelMedium)
        }
        if (value == null) {
            ContainedLoadingIndicator()
        } else {
            val animatedProgress by animateFloatAsState(
                targetValue = value.coerceIn(0f, 1f),
                animationSpec = BloomMotion.effects(reduceMotion),
                label = "progress",
            )
            LinearWavyProgressIndicator(
                progress = { animatedProgress },
                modifier = Modifier.fillMaxWidth(),
            )
        }
    }
}

@Composable
private fun BloomControlMenu(
    node: BloomTreeNode,
    store: BloomTreeStore,
    modifier: Modifier,
) {
    var expanded by remember { mutableStateOf(false) }
    val icon = BloomIconMapper.resolve(node.nullableString("icon"))
    Box(modifier = modifier) {
        FilledTonalButton(onClick = { expanded = true }) {
            if (icon != null) {
                Icon(icon, contentDescription = null, modifier = Modifier.size(18.dp))
                Spacer(Modifier.width(6.dp))
            }
            Text(node.string("label"))
        }
        DropdownMenu(expanded = expanded, onDismissRequest = { expanded = false }) {
            BloomMenuChildren(node.childIds, store) { expanded = false }
        }
    }
}

@Composable
internal fun BloomMenuChildren(
    childIds: List<String>,
    store: BloomTreeStore,
    onDismiss: () -> Unit,
) {
    for (cid in childIds) {
        val child = store.nodeOrNull(cid) ?: continue
        when (child.type) {
            "divider" -> HorizontalDivider()
            "button" -> {
                val icon = BloomIconMapper.resolve(child.nullableString("icon"))
                DropdownMenuItem(
                    text = { Text(child.string("label")) },
                    leadingIcon = icon?.let { vec -> { Icon(vec, contentDescription = null) } },
                    enabled = child.bool("enabled", true),
                    onClick = {
                        onDismiss()
                        store.emitTreeEvent(child.id, "press", null)
                    },
                )
            }
            "toggle" -> {
                val checked = child.bool("value")
                DropdownMenuItem(
                    text = { Text("${if (checked) "✓ " else ""}${child.string("label")}") },
                    onClick = {
                        onDismiss()
                        store.emitTreeEvent(child.id, "change", !checked)
                    },
                )
            }
            "section" -> {
                val title = child.nullableString("title")
                if (!title.isNullOrEmpty()) {
                    Text(
                        title,
                        style = MaterialTheme.typography.labelSmall,
                        color = MaterialTheme.colorScheme.onSurfaceVariant,
                        modifier = Modifier.padding(horizontal = 12.dp, vertical = 4.dp),
                    )
                }
                BloomMenuChildren(child.childIds, store, onDismiss)
            }
            "menu" -> {
                var subExpanded by remember { mutableStateOf(false) }
                DropdownMenuItem(
                    text = { Text(child.string("label")) },
                    onClick = { subExpanded = true },
                )
                DropdownMenu(expanded = subExpanded, onDismissRequest = { subExpanded = false }) {
                    BloomMenuChildren(child.childIds, store) {
                        subExpanded = false
                        onDismiss()
                    }
                }
            }
            else -> {
                Box(modifier = Modifier.clickable { onDismiss() }.padding(horizontal = 12.dp, vertical = 8.dp)) {
                    BloomTreeNodeById(id = cid, store = store)
                }
            }
        }
    }
}
