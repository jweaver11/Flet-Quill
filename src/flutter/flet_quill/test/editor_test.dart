import 'package:flet/flet.dart';
import 'package:flet_quill/src/flet_quill.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_quill/flutter_quill.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  for (final standalone in [false, true]) {
    for (final enabled in [null, false, true]) {
      testWidgets(
          '${standalone ? 'standalone' : 'combined'} editor selection menu: $enabled',
          (tester) async {
        debugDefaultTargetPlatformOverride = TargetPlatform.windows;
        try {
          final backend = FletBackend(
            pageUri: Uri.parse('uri'),
            assetsDir: '',
            extensions: [],
            multiView: false,
          );
          final control = Control(
            id: 3,
            type: standalone ? 'FletQuillEditor' : 'FletQuill',
            properties: {
              'controller_id': 'selection-menu-test-$enabled',
              if (enabled != null) 'enable_selection_toolbar': enabled,
              'text_data': [
                {'insert': 'Hello world\n'}
              ],
            },
            backend: backend,
          );
          await tester.pumpWidget(MaterialApp(
            home: Scaffold(
              body: standalone
                  ? FletQuillEditorControl(control: control)
                  : FletQuillControl(control: control),
            ),
          ));

          final editor = tester.widget<QuillEditor>(find.byType(QuillEditor));
          final point = tester.getTopLeft(find.byType(QuillEditor)) +
              const Offset(20, 10);
          final mouse = await tester.createGesture(
            kind: PointerDeviceKind.mouse,
            buttons: kSecondaryMouseButton,
          );
          await mouse.addPointer(location: point);
          await mouse.down(point);
          await mouse.up();
          await tester.pumpAndSettle();

          expect(find.byType(AdaptiveTextSelectionToolbar),
              enabled == true ? findsOneWidget : findsNothing);
          expect(find.text('Select all'),
              enabled == true ? findsOneWidget : findsNothing);
          expect(tester.takeException(), isNull);

          await tester.tap(find.byType(QuillEditor));
          await tester.pump();
          await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
          await tester.sendKeyEvent(LogicalKeyboardKey.keyA);
          await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
          await tester.pump();
          expect(editor.controller.selection.isCollapsed, isFalse);

          await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
          await tester.sendKeyEvent(LogicalKeyboardKey.keyX);
          await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
          await tester.pump();
          expect(editor.controller.document.toPlainText(), '\n');
        } finally {
          debugDefaultTargetPlatformOverride = null;
        }
      });
    }
  }

  testWidgets('combined editor has no built-in page break button',
      (tester) async {
    final backend = FletBackend(
      pageUri: Uri.parse('uri'),
      assetsDir: '',
      extensions: [],
      multiView: false,
    );
    final control = Control(
      id: 3,
      type: 'FletQuill',
      properties: {
        'text_data': [
          {'insert': 'Hello\n'}
        ],
      },
      backend: backend,
    );

    await tester.pumpWidget(MaterialApp(
      home: Scaffold(body: FletQuillControl(control: control)),
    ));

    final toolbar = tester.widget<QuillSimpleToolbar>(
      find.byType(QuillSimpleToolbar),
    );
    expect(toolbar.config.customButtons, isEmpty);
    expect(find.byIcon(Icons.insert_page_break), findsNothing);
    expect(toolbar.controller.document.toPlainText(), 'Hello\n');
  });

  testWidgets('standalone toolbar has no built-in page break button',
      (tester) async {
    final backend = FletBackend(
      pageUri: Uri.parse('uri'),
      assetsDir: '',
      extensions: [],
      multiView: false,
    );
    final editor = Control(
      id: 3,
      type: 'FletQuillEditor',
      properties: {
        'controller_id': 'standalone-test',
        'text_data': [
          {'insert': 'Hello\n'}
        ],
      },
      backend: backend,
    );
    final toolbar = Control(
      id: 4,
      type: 'FletQuillToolbar',
      properties: {'controller_id': 'standalone-test'},
      backend: backend,
    );

    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: Column(
          children: [
            FletQuillToolbarControl(control: toolbar),
            Expanded(child: FletQuillEditorControl(control: editor)),
          ],
        ),
      ),
    ));
    await tester.pump();

    final quillToolbar = tester.widget<QuillSimpleToolbar>(
      find.byType(QuillSimpleToolbar),
    );
    expect(quillToolbar.config.customButtons, isEmpty);
    expect(find.byIcon(Icons.insert_page_break), findsNothing);
    expect(quillToolbar.controller.document.toPlainText(), 'Hello\n');
  });
}
