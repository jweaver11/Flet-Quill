import 'package:flet/flet.dart';
import 'package:flutter/material.dart';
import 'package:material_ui/material_ui.dart' as mui;
import 'package:flutter_quill/flutter_quill.dart';
import 'package:flutter_quill/quill_delta.dart';
import 'dart:convert';
import 'dart:typed_data';

import 'document.dart';

// ---------------------------------------------------------------------------
// Image paste blocking — top-level so they work in const QuillClipboardConfig.
// ---------------------------------------------------------------------------
Future<String?> _rejectImagePaste(Uint8List _) async => null;

Future<Delta?> _stripImagesFromDelta(Delta delta, bool isExternal) async {
  final ops = delta.toJson();
  final filtered = <dynamic>[];
  for (final op in ops) {
    final opMap = op;
    final insert = opMap['insert'];
    if (insert is Map &&
        (insert.containsKey('image') || insert.containsKey('video'))) {
      continue;
    }
    filtered.add(opMap);
  }
  return Delta.fromJson(filtered);
}

// Font size items shown in the toolbar dropdown (display label → stored value).
const _kFontSizeItems = {
  '8': '8',
  '10': '10',
  '12': '12',
  '14': '14',
  '16': '16',
  '20': '20',
  '24': '24',
  '32': '32',
  '48': '48',
  '64': '64',
};

// Parse a font_sizes list from the control (e.g. [8, 10, 12, 16]) into the
// Map<String, String> format expected by QuillToolbarFontSizeButtonOptions.
Map<String, String> _parseFontSizes(Control control) {
  final raw = control.get('font_sizes');
  if (raw == null) return _kFontSizeItems;
  final list = raw is List ? raw : <dynamic>[];
  if (list.isEmpty) return _kFontSizeItems;
  return {for (final s in list) s.toString(): s.toString()};
}

// ---------------------------------------------------------------------------
// Registry entry — a controller + focus node for one logical editor.
// ---------------------------------------------------------------------------
class _EditorEntry {
  final QuillController controller;
  final FocusNode focusNode;
  _EditorEntry({required this.controller, required this.focusNode});
}

// ---------------------------------------------------------------------------
// Shared registry — lets toolbar and editors pair via a controller_id string.
// ---------------------------------------------------------------------------
class QuillControllerRegistry extends ChangeNotifier {
  static final QuillControllerRegistry _instance =
      QuillControllerRegistry._internal();
  factory QuillControllerRegistry() => _instance;
  QuillControllerRegistry._internal();

  final Map<String, _EditorEntry> _entries = {};

  _EditorEntry getOrCreate(String id, {Document? initialDocument}) {
    if (!_entries.containsKey(id)) {
      final controller = QuillController(
        document: initialDocument ?? Document(),
        selection: const TextSelection.collapsed(offset: 0),
        config: const QuillControllerConfig(
          clipboardConfig: QuillClipboardConfig(
            onImagePaste: _rejectImagePaste,
            onRichTextPaste: _stripImagesFromDelta,
          ),
        ),
      );
      _entries[id] = _EditorEntry(
        controller: controller,
        focusNode: FocusNode(),
      );
      WidgetsBinding.instance.addPostFrameCallback((_) => notifyListeners());
    }
    return _entries[id]!;
  }

  QuillController? getController(String id) => _entries[id]?.controller;
  FocusNode? getFocusNode(String id) => _entries[id]?.focusNode;
}

// ---------------------------------------------------------------------------
// Shared toolbar config builder.
// ---------------------------------------------------------------------------
QuillSimpleToolbarConfig _toolbarConfig({
  required bool showDividers,
  required bool showLineHeightButton,
  required bool centerToolbar,
  required QuillController controller,
  Map<String, String> fontSizeItems = _kFontSizeItems,
  List<Widget> toolbarButtons = const <Widget>[],
  VoidCallback? afterButtonPressed,
}) {
  return QuillSimpleToolbarConfig(
    showDividers: showDividers,
    showLineHeightButton: showLineHeightButton,
    toolbarIconAlignment:
        centerToolbar ? WrapAlignment.center : WrapAlignment.start,
    showSearchButton: false,
    showFontFamily: false,
    showColorButton: false,
    showBackgroundColorButton: false,
    showLink: false,
    customButtons: [
      for (final button in toolbarButtons)
        QuillToolbarCustomButtonOptions(
          icon: button,
        ),
    ],
    buttonOptions: QuillSimpleToolbarButtonOptions(
      base: QuillToolbarBaseButtonOptions(
        afterButtonPressed: afterButtonPressed,
      ),
      fontSize: QuillToolbarFontSizeButtonOptions(items: fontSizeItems),
    ),
  );
}

// Flutter's stock selection toolbar renders as a full-page grey layer on
// right-click under Flet 1.x, so build a compact menu ourselves. A builder is
// always supplied (empty when the toolbar is disabled) so flutter_quill never
// falls back to the stock toolbar.
// Flet 1.x draws its theme with the material_ui package, while flutter_quill
// still uses the Material library bundled with Flutter. Those Theme widgets are
// unrelated, so Quill would otherwise see Flutter's default (purple, light)
// theme. Translate Flet's color scheme into a Flutter ThemeData for Quill.
ThemeData _quillTheme(BuildContext context) {
  final flet = mui.Theme.of(context);
  final s = flet.colorScheme;
  final scheme = ColorScheme(
    brightness: s.brightness,
    primary: s.primary,
    onPrimary: s.onPrimary,
    primaryContainer: s.primaryContainer,
    onPrimaryContainer: s.onPrimaryContainer,
    secondary: s.secondary,
    onSecondary: s.onSecondary,
    secondaryContainer: s.secondaryContainer,
    onSecondaryContainer: s.onSecondaryContainer,
    tertiary: s.tertiary,
    onTertiary: s.onTertiary,
    tertiaryContainer: s.tertiaryContainer,
    onTertiaryContainer: s.onTertiaryContainer,
    error: s.error,
    onError: s.onError,
    errorContainer: s.errorContainer,
    onErrorContainer: s.onErrorContainer,
    surface: s.surface,
    onSurface: s.onSurface,
    surfaceDim: s.surfaceDim,
    surfaceBright: s.surfaceBright,
    surfaceContainerLowest: s.surfaceContainerLowest,
    surfaceContainerLow: s.surfaceContainerLow,
    surfaceContainer: s.surfaceContainer,
    surfaceContainerHigh: s.surfaceContainerHigh,
    surfaceContainerHighest: s.surfaceContainerHighest,
    onSurfaceVariant: s.onSurfaceVariant,
    outline: s.outline,
    outlineVariant: s.outlineVariant,
    shadow: s.shadow,
    scrim: s.scrim,
    inverseSurface: s.inverseSurface,
    onInverseSurface: s.onInverseSurface,
    inversePrimary: s.inversePrimary,
    surfaceTint: s.surfaceTint,
  );
  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    brightness: scheme.brightness,
    fontFamily: flet.textTheme.bodyMedium?.fontFamily,
    canvasColor: scheme.surface,
  );
}

// Localizations plus the translated theme, shared by every Quill widget.
Widget _quillScope({required BuildContext context, required Widget child}) {
  return Theme(
    data: _quillTheme(context),
    child: Localizations.override(
      context: context,
      delegates: const [FlutterQuillLocalizations.delegate],
      child: child,
    ),
  );
}

// Compact context menu built from the Quill theme above.
QuillEditorContextMenuBuilder _contextMenuBuilderFor(
  Control control,
  ThemeData theme,
) {
  return (BuildContext context, QuillRawEditorState rawEditorState) {
    if (!control.getBool('enable_selection_toolbar', false)!) {
      return const SizedBox.shrink();
    }
    final anchor = rawEditorState.contextMenuAnchors.primaryAnchor;
    final items = rawEditorState.contextMenuButtonItems;
    String label(ContextMenuButtonItem item) =>
        item.label ??
        switch (item.type) {
          ContextMenuButtonType.cut => 'Cut',
          ContextMenuButtonType.copy => 'Copy',
          ContextMenuButtonType.paste => 'Paste',
          ContextMenuButtonType.selectAll => 'Select all',
          _ => 'Action',
        };
    // Compact, explicitly sized menu so it can never expand over the page.
    return Theme(
      data: theme,
      child: Stack(
        children: [
          Positioned(
            left: anchor.dx,
            top: anchor.dy,
            child: TextFieldTapRegion(
              child: SizedBox(
                width: 160,
                child: Material(
                  elevation: 4,
                  borderRadius: BorderRadius.circular(6),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      for (final item in items)
                        InkWell(
                          onTap: item.onPressed,
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 8,
                            ),
                            child: Text(label(item)),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  };
}

// Post-frame focus request helper.
void _requestFocus(FocusNode node) {
  WidgetsBinding.instance.addPostFrameCallback((_) => node.requestFocus());
}

List<Widget> _buildToolbarButtons(Control control) {
  return control.buildWidgets('toolbar_buttons');
}

class FletQuillControl extends StatefulWidget {
  final Control control;

  const FletQuillControl({super.key, required this.control});

  @override
  State<FletQuillControl> createState() => _FletQuillControlState();
}

class _FletQuillControlState extends State<FletQuillControl> {
  late QuillController _controller;
  late FocusNode _focusNode;

  @override
  void initState() {
    super.initState();
    _controller = QuillController(
      document: parseDocument(widget.control.get('text_data')),
      selection: const TextSelection.collapsed(offset: 0),
      config: const QuillControllerConfig(
        clipboardConfig: QuillClipboardConfig(
          onImagePaste: _rejectImagePaste,
          onRichTextPaste: _stripImagesFromDelta,
        ),
      ),
    );
    _focusNode = FocusNode();
    widget.control.addInvokeMethodListener(_invokeMethod);
  }

  Future<dynamic> _invokeMethod(String name, dynamic args) async {
    if (name == 'get_delta') {
      return jsonEncode(_controller.document.toDelta().toJson());
    }
    throw Exception('Unknown FletQuill method: $name');
  }

  @override
  void dispose() {
    widget.control.removeInvokeMethodListener(_invokeMethod);
    _controller.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final placeholderText = widget.control.getString('placeholder_text', '')!;
    final showToolbarDivider = widget.control.getBool(
      'show_toolbar_divider',
      true,
    )!;
    final showLineHeightButton = widget.control.getBool(
      'show_line_height_button',
      false,
    )!;
    final centerToolbar = widget.control.getBool('center_toolbar', false)!;
    final fontSizeItems = _parseFontSizes(widget.control);
    final toolbarButtons = _buildToolbarButtons(widget.control);

    return LayoutControl(
      control: widget.control,
      child: _quillScope(
        context: context,
        child: Column(
          crossAxisAlignment: centerToolbar
              ? CrossAxisAlignment.center
              : CrossAxisAlignment.start,
          children: [
            QuillSimpleToolbar(
              controller: _controller,
              config: _toolbarConfig(
                showDividers: showToolbarDivider,
                showLineHeightButton: showLineHeightButton,
                centerToolbar: centerToolbar,
                controller: _controller,
                fontSizeItems: fontSizeItems,
                toolbarButtons: toolbarButtons,
                afterButtonPressed: () => _requestFocus(_focusNode),
              ),
            ),
            Expanded(
              child: QuillEditor.basic(
                focusNode: _focusNode,
                controller: _controller,
                config: QuillEditorConfig(
                  placeholder: placeholderText,
                  enableSelectionToolbar: true,
                  contextMenuBuilder: _contextMenuBuilderFor(
                    widget.control,
                    _quillTheme(context),
                  ),
                  textSelectionThemeData: TextSelectionThemeData(
                    cursorColor: _quillTheme(context).colorScheme.primary,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// FletQuillEditor — standalone editor participating in the shared registry.
// ---------------------------------------------------------------------------
class FletQuillEditorControl extends StatefulWidget {
  final Control control;

  const FletQuillEditorControl({super.key, required this.control});

  @override
  State<FletQuillEditorControl> createState() => _FletQuillEditorControlState();
}

class _FletQuillEditorControlState extends State<FletQuillEditorControl> {
  _EditorEntry? _entry;
  String? _currentControllerId;

  void _syncEntry() {
    final id = widget.control.getString('controller_id', 'default')!;
    if (id == _currentControllerId) return;
    _currentControllerId = id;
    _entry = QuillControllerRegistry().getOrCreate(
      id,
      initialDocument: parseDocument(widget.control.get('text_data')),
    );
  }

  @override
  void initState() {
    super.initState();
    _syncEntry();
    widget.control.addInvokeMethodListener(_invokeMethod);
  }

  Future<dynamic> _invokeMethod(String name, dynamic args) async {
    if (name == 'get_delta') {
      return jsonEncode(_entry!.controller.document.toDelta().toJson());
    }
    throw Exception('Unknown FletQuillEditor method: $name');
  }

  @override
  void didUpdateWidget(FletQuillEditorControl oldWidget) {
    super.didUpdateWidget(oldWidget);
    _syncEntry();
  }

  @override
  void dispose() {
    widget.control.removeInvokeMethodListener(_invokeMethod);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final placeholder = widget.control.getString('placeholder_text', '')!;

    return LayoutControl(
      control: widget.control,
      child: _quillScope(
        context: context,
        child: QuillEditor.basic(
          focusNode: _entry!.focusNode,
          controller: _entry!.controller,
          config: QuillEditorConfig(
            placeholder: placeholder,
            enableSelectionToolbar: true,
            contextMenuBuilder: _contextMenuBuilderFor(
              widget.control,
              _quillTheme(context),
            ),
            textSelectionThemeData: TextSelectionThemeData(
              cursorColor: _quillTheme(context).colorScheme.primary,
            ),
          ),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// FletQuillToolbar — standalone toolbar driving a registry controller.
// ---------------------------------------------------------------------------
class FletQuillToolbarControl extends StatefulWidget {
  final Control control;

  const FletQuillToolbarControl({super.key, required this.control});

  @override
  State<FletQuillToolbarControl> createState() =>
      _FletQuillToolbarControlState();
}

class _FletQuillToolbarControlState extends State<FletQuillToolbarControl> {
  @override
  void initState() {
    super.initState();
    widget.control.addListener(_onChanged);
    QuillControllerRegistry().addListener(_onChanged);
  }

  @override
  void didUpdateWidget(FletQuillToolbarControl oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.control != widget.control) {
      oldWidget.control.removeListener(_onChanged);
      widget.control.addListener(_onChanged);
    }
  }

  @override
  void dispose() {
    widget.control.removeListener(_onChanged);
    QuillControllerRegistry().removeListener(_onChanged);
    super.dispose();
  }

  void _onChanged() => setState(() {});

  @override
  Widget build(BuildContext context) {
    final controllerId = widget.control.getString('controller_id', 'default')!;
    final showDividers = widget.control.getBool('show_toolbar_divider', true)!;
    final showLineHeightButton = widget.control.getBool(
      'show_line_height_button',
      true,
    )!;
    final centerToolbar = widget.control.getBool('center_toolbar', false)!;

    final fontSizeItems = _parseFontSizes(widget.control);
    final toolbarButtons = _buildToolbarButtons(widget.control);
    final controller = QuillControllerRegistry().getController(controllerId);
    final focusNode = QuillControllerRegistry().getFocusNode(controllerId);

    if (controller == null) {
      return const SizedBox.shrink();
    }

    return _quillScope(
      context: context,
      child: QuillSimpleToolbar(
        key: ValueKey(controllerId),
        controller: controller,
        config: _toolbarConfig(
          showDividers: showDividers,
          showLineHeightButton: showLineHeightButton,
          centerToolbar: centerToolbar,
          controller: controller,
          fontSizeItems: fontSizeItems,
          toolbarButtons: toolbarButtons,
          afterButtonPressed:
              focusNode != null ? () => _requestFocus(focusNode) : null,
        ),
      ),
    );
  }
}
