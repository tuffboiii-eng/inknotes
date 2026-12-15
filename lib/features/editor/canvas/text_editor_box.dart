import 'package:cupertino_ui/cupertino_ui.dart';

import '../../../l10n/gen/app_localizations.dart';
import '../editor_controller.dart';
import '../elements/page_element.dart';

/// Eingabefeld über einer Textbox, die gerade bearbeitet wird.
/// Liegt im Seiten-Koordinatensystem und zoomt daher mit.
class TextEditorBox extends StatefulWidget {
  const TextEditorBox({
    super.key,
    required this.controller,
    required this.element,
  });

  final EditorController controller;
  final TextElement element;

  @override
  State<TextEditorBox> createState() => _TextEditorBoxState();
}

class _TextEditorBoxState extends State<TextEditorBox> {
  late final TextEditingController _text = TextEditingController(
    text: widget.element.text,
  );
  final _focus = FocusNode();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _focus.requestFocus();
    });
  }

  @override
  void dispose() {
    _text.dispose();
    _focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final el = widget.element;
    return DecoratedBox(
      decoration: BoxDecoration(
        border: Border.all(color: const Color(0x993A63D2), width: 1),
        borderRadius: BorderRadius.circular(3),
      ),
      child: MediaQuery.withNoTextScaling(
        child: CupertinoTextField.borderless(
          controller: _text,
          focusNode: _focus,
          padding: EdgeInsets.zero,
          maxLines: null,
          style: el.style,
          placeholder: AppLocalizations.of(context).textPlaceholder,
          placeholderStyle: el.style.copyWith(
            color: el.style.color!.withValues(alpha: 0.35),
          ),
          cursorColor: const Color(0xFF3A63D2),
          onChanged: (v) => widget.controller.updateEditingText(text: v),
        ),
      ),
    );
  }
}
