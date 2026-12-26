import 'package:flutter/material.dart';

class StatefulTextField extends StatefulWidget {
  final String initialValue;
  final ValueChanged<String> onChanged;
  final InputDecoration? decoration;
  final TextStyle? style;
  final int? minLines;
  final int? maxLines;

  const StatefulTextField({
    super.key,
    required this.initialValue,
    required this.onChanged,
    this.decoration,
    this.style,
    this.minLines,
    this.maxLines = 1,
  });

  @override
  State<StatefulTextField> createState() => _StatefulTextFieldState();
}

class _StatefulTextFieldState extends State<StatefulTextField> {
  late TextEditingController _controller;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.initialValue);
  }

  @override
  void didUpdateWidget(StatefulTextField oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.initialValue != oldWidget.initialValue &&
        widget.initialValue != _controller.text) {
      _controller.text = widget.initialValue;
      // selection at end
      _controller.selection = TextSelection.fromPosition(
          TextPosition(offset: _controller.text.length));
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final singleLine = (widget.maxLines ?? 1) == 1;
    return TextField(
      controller: _controller,
      decoration: widget.decoration,
      style: widget.style,
      minLines: widget.minLines,
      maxLines: widget.maxLines,
      // Single-line fields (main task) save on every keystroke already;
      // Done just puts the keyboard away instead of leaving the user to
      // tap outside it (flow-cost audit 2026-12-26). Multi-line fields
      // (reflection) keep Enter as a newline.
      textInputAction: singleLine ? TextInputAction.done : TextInputAction.newline,
      onSubmitted: singleLine ? (_) => FocusScope.of(context).unfocus() : null,
      onChanged: widget.onChanged,
    );
  }
}
