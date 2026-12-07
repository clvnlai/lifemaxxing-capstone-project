import 'package:flutter/material.dart';
import 'package:lifemaxxing/screens/health_widgets.dart';
import 'package:lifemaxxing/screens/magic_widgets.dart';
import 'package:lifemaxxing/services/magic_service.dart';

/// Quick capture: type a sentence, check what the AI understood, then save.
Future<void> showMagicBox(BuildContext context) {
  final messenger = ScaffoldMessenger.of(context);
  return showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    backgroundColor: hBg,
    builder: (_) => _MagicSheet(messenger: messenger),
  );
}

class _MagicSheet extends StatefulWidget {
  final ScaffoldMessengerState messenger;
  const _MagicSheet({required this.messenger});

  @override
  State<_MagicSheet> createState() => _MagicSheetState();
}

class _MagicSheetState extends State<_MagicSheet> {
  final _svc = MagicService();
  final _text = TextEditingController();
  List<MagicEntry>? _entries; // null while still typing
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  Future<void> _read() async {
    FocusScope.of(context).unfocus();
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final list = await _svc.parse(_text.text);
      if (mounted) setState(() => _entries = list);
    } on MagicException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } catch (e) {
      debugPrint('Magic box error: $e');
      if (mounted) setState(() => _error = 'Something went wrong. Please try again.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _save() async {
    final list = _entries!;
    for (final e in list) {
      final p = magicProblem(e);
      if (p != null) {
        setState(() => _error = p);
        return;
      }
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await _svc.save(list);
      if (!mounted) return;
      Navigator.pop(context);
      widget.messenger
        ..clearSnackBars()
        ..showSnackBar(SnackBar(
            content: Text(
                'Saved ${list.length} ${list.length == 1 ? 'entry' : 'entries'}')));
    } catch (e) {
      debugPrint('Magic box save error: $e');
      if (mounted) {
        setState(() {
          _busy = false;
          _error = 'Could not save. Check your connection and try again.';
        });
      }
    }
  }

  Widget _inputStage() => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          const Text('Log several things at once. Nothing is saved until you confirm.',
              style: TextStyle(color: hMuted, fontSize: 13)),
          const SizedBox(height: 12),
          TextField(
            controller: _text,
            autofocus: true,
            minLines: 2,
            maxLines: 4,
            maxLength: 500,
            textInputAction: TextInputAction.done,
            onSubmitted: (_) => _busy ? null : _read(),
            decoration: const InputDecoration(
              hintText: 'lunch 12, gym 45 min, slept 6h, report due Friday',
              filled: true,
              fillColor: hCard,
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 8),
          FilledButton.icon(
            style: FilledButton.styleFrom(backgroundColor: hInk),
            icon: _busy
                ? const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(
                        strokeWidth: 2, color: Colors.white))
                : const Icon(Icons.auto_awesome),
            label: Text(_busy ? 'Reading…' : 'Read it'),
            onPressed: _busy ? null : _read,
          ),
        ],
      );

  Widget _confirmStage() {
    final list = _entries!;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text('“${_text.text.trim()}”',
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(color: hMuted, fontSize: 13)),
        const SizedBox(height: 12),
        if (list.isEmpty)
          const HCard(
            child: Text('Everything removed. Go back to try again.',
                style: TextStyle(color: hMuted)),
          ),
        for (final e in list)
          MagicEntryCard(
            key: ObjectKey(e),
            entry: e,
            habits: _svc.habits,
            onRemove: () => setState(() => list.remove(e)),
          ),
        const SizedBox(height: 4),
        Row(
          children: [
            Expanded(
              child: OutlinedButton(
                style: OutlinedButton.styleFrom(foregroundColor: hInk),
                onPressed: _busy
                    ? null
                    : () => setState(() {
                          _entries = null;
                          _error = null;
                        }),
                child: const Text('Back'),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: FilledButton(
                style: FilledButton.styleFrom(backgroundColor: hInk),
                onPressed: _busy || list.isEmpty ? null : _save,
                child: Text(_busy ? 'Saving…' : 'Save ${list.length}'),
              ),
            ),
          ],
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.fromLTRB(
          16, 16, 16, MediaQuery.of(context).viewInsets.bottom + 16),
      child: ConstrainedBox(
        constraints: BoxConstraints(
            maxHeight: MediaQuery.of(context).size.height * 0.85),
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  const Icon(Icons.auto_awesome, color: hInk),
                  const SizedBox(width: 8),
                  Text(_entries == null ? 'Magic box' : 'Check before saving',
                      style: const TextStyle(
                          color: hInk, fontSize: 18, fontWeight: FontWeight.w700)),
                ],
              ),
              const SizedBox(height: 8),
              if (_error != null) ...[
                Text(_error!,
                    style: TextStyle(color: Theme.of(context).colorScheme.error)),
                const SizedBox(height: 8),
              ],
              _entries == null ? _inputStage() : _confirmStage(),
            ],
          ),
        ),
      ),
    );
  }
}
