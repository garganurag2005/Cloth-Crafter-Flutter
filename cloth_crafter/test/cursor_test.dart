import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:cloth_crafter/main.dart';

void main() {
  testWidgets('move cursor within measurements and undo accidental deletion', (
    t,
  ) async {
    const original =
        'Shoulder-18 inches\nSleeve Length 25 inches\nJacket Length 29';
    Data? saved;
    await t.pumpWidget(
      MaterialApp(
        home: Editor(
          'New request',
          const {'measurements': 'Measurements with units'},
          (data) async {
            saved = data;
          },
          onboarding: true,
        ),
      ),
    );
    final field = find.byType(TextFormField);
    await t.enterText(field, original);
    await t.pumpAndSettle();
    final state = t.state<EditableTextState>(find.byType(EditableText));
    final render = state.renderEditable;
    final c = state.widget.controller;
    final offset = original.indexOf('25') + 1;
    final point = render.localToGlobal(
      render.getLocalRectForCaret(TextPosition(offset: offset)).center,
    );
    for (int i = 0; i < 3; i++) {
      await t.tapAt(point);
      await t.pump(const Duration(milliseconds: 80));
      expect(c.selection.isCollapsed, isTrue);
      expect(c.selection.extentOffset, offset);
    }
    final edited = original.replaceFirst('25', '26');
    t.testTextInput.updateEditingValue(
      TextEditingValue(
        text: edited,
        selection: TextSelection.collapsed(offset: offset + 1),
      ),
    );
    await t.pump();
    await t.enterText(field, edited.replaceFirst('inches\nJacket Length', ''));
    await t.pump();
    await t.tap(find.byTooltip('Undo edit'));
    await t.pump();
    expect(c.text, edited);
    expect(c.selection.isCollapsed, isTrue);
    await t.tap(find.text('Save'));
    await t.pump();
    expect(saved?['measurements'], edited);
  });
}
