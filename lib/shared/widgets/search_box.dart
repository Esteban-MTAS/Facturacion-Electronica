import 'dart:async';

import 'package:flutter/material.dart';

/// Campo de búsqueda redondeado que espera a que el usuario deje de
/// escribir antes de avisar, para no superar el límite de llamadas.
class SearchBox extends StatefulWidget {
  final String hint;
  final ValueChanged<String> onSearch;
  final Duration delay;

  const SearchBox({
    super.key,
    required this.hint,
    required this.onSearch,
    this.delay = const Duration(milliseconds: 500),
  });

  @override
  State<SearchBox> createState() => _SearchBoxState();
}

class _SearchBoxState extends State<SearchBox> {
  final _controller = TextEditingController();
  Timer? _timer;

  @override
  void dispose() {
    _timer?.cancel();
    _controller.dispose();
    super.dispose();
  }

  void _changed(String text) {
    _timer?.cancel();
    setState(() {});
    _timer = Timer(widget.delay, () => widget.onSearch(text.trim()));
  }

  void _clear() {
    _timer?.cancel();
    _controller.clear();
    setState(() {});
    widget.onSearch('');
  }

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: _controller,
      onChanged: _changed,
      textInputAction: TextInputAction.search,
      onSubmitted: (text) {
        _timer?.cancel();
        widget.onSearch(text.trim());
      },
      decoration: InputDecoration(
        hintText: widget.hint,
        prefixIcon: const Icon(Icons.search_rounded),
        suffixIcon: _controller.text.isEmpty
            ? null
            : IconButton(
                tooltip: 'Borrar búsqueda',
                icon: const Icon(Icons.close_rounded),
                onPressed: _clear,
              ),
        filled: true,
        fillColor: Theme.of(context).colorScheme.surface,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(28),
          borderSide: BorderSide.none,
        ),
      ),
    );
  }
}
