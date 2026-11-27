import 'dart:math';

import 'package:flutter/material.dart';
import 'package:hive/hive.dart';

import '../../core/widgets/app_scaffold.dart';
import '../../core/palette_state.dart';
import 'assistant_api.dart';

class AssistantScreen extends StatefulWidget {
  const AssistantScreen({super.key});
  @override
  State<AssistantScreen> createState() => _AssistantScreenState();
}

class _AssistantScreenState extends State<AssistantScreen> {
  final _input = TextEditingController();
  final _scroll = ScrollController();
  final _messages = <Map<String, String>>[];
  static const _url = String.fromEnvironment('VESSEL_ASSISTANT_URL');
  static const _accessCode = String.fromEnvironment(
    'VESSEL_ASSISTANT_ACCESS_CODE',
  );
  final _chats = <Map<String, dynamic>>[];
  String? _chatId;
  String? _pendingId;
  String? _error;
  bool _busy = false;

  Uri? get _endpoint {
    final uri = Uri.tryParse(_url);
    return uri != null && uri.scheme == 'https' && uri.host.isNotEmpty
        ? uri
        : null;
  }

  @override
  void initState() {
    super.initState();
    final saved = Hive.box('settings')
        .get('assistant_chats', defaultValue: <dynamic>[]);
    if (saved is List) {
      for (final value in saved) {
        if (value is Map &&
            value['id'] is String &&
            value['messages'] is List) {
          _chats.add(Map<String, dynamic>.from(value));
        }
      }
    }
  }

  Future<void> _saveChat() async {
    if (_messages.isEmpty) return;
    _chatId ??= DateTime.now().microsecondsSinceEpoch.toString();
    _chats.removeWhere((c) => c['id'] == _chatId);
    final title = _messages.first['content']!.replaceAll(RegExp(r'\s+'), ' ');
    _chats.insert(0, {
      'id': _chatId,
      'title': title.length > 60 ? '${title.substring(0, 60)}…' : title,
      'updated': DateTime.now().toIso8601String(),
      'pendingId': _pendingId,
      'messages': _messages.map((m) => Map<String, String>.from(m)).toList(),
    });
    try {
      await Hive.box('settings').put('assistant_chats', List.of(_chats));
    } catch (_) {
      if (mounted) {
        setState(() => _error = 'Could not save chat history on this device.');
      }
    }
  }

  Future<void> _history() async {
    final selected = await showDialog<String>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, refresh) => AlertDialog(
          title: const Text('Recent chats'),
          content: SizedBox(
            width: 480,
            height: 360,
            child: _chats.isEmpty
                ? const Center(child: Text('No saved chats yet.'))
                : ListView.builder(
                    itemCount: _chats.length,
                    itemBuilder: (context, index) {
                      final chat = _chats[index];
                      final date = DateTime.tryParse(
                        chat['updated'] as String? ?? '',
                      );
                      return ListTile(
                        title: Text(
                          chat['title'] as String? ?? 'Chat',
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                        subtitle: date == null
                            ? null
                            : Text(
                                '${date.day}.${date.month}.${date.year} ${date.hour.toString().padLeft(2, '0')}:${date.minute.toString().padLeft(2, '0')}',
                              ),
                        onTap: () =>
                            Navigator.pop(dialogContext, chat['id'] as String),
                        trailing: IconButton(
                          tooltip: 'Delete chat',
                          icon: const Icon(Icons.delete_outline),
                          onPressed: () async {
                            final id = chat['id'];
                            final next = _chats
                                .where((c) => c['id'] != id)
                                .toList();
                            try {
                              await Hive.box('settings')
                                  .put('assistant_chats', next);
                              if (!mounted || !dialogContext.mounted) return;
                              refresh(() {
                                _chats.removeWhere((c) => c['id'] == id);
                              });
                              if (_chatId == id) _newChat();
                            } catch (_) {
                              if (dialogContext.mounted) {
                                ScaffoldMessenger.of(dialogContext)
                                    .showSnackBar(
                                      const SnackBar(
                                        content: Text('Could not delete chat.'),
                                      ),
                                    );
                              }
                            }
                          },
                        ),
                      );
                    },
                  ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Close'),
            ),
          ],
        ),
      ),
    );
    if (!mounted || selected == null) return;
    final chat = _chats.firstWhere((c) => c['id'] == selected);
    setState(() {
      _chatId = selected;
      _messages.clear();
      for (final m in chat['messages'] as List) {
        _messages.add(Map<String, String>.from(m as Map));
      }
      _pendingId = chat['pendingId'] as String?;
      _error = _pendingId == null
          ? null
          : 'The last request has no saved reply. Retry to continue.';
      _input.clear();
    });
  }

  @override
  void dispose() {
    _input.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _newChat() {
    setState(() {
      _messages.clear();
      _chatId = null;
      _input.clear();
      _pendingId = null;
      _error = null;
    });
  }

  Future<void> _send({bool retry = false}) async {
    if (_busy) return;
    if (_endpoint == null || _accessCode.isEmpty) {
      setState(
        () => _error =
            'The assistant is not available yet. Please try again later.',
      );
      return;
    }
    if (!retry) {
      final text = _input.text.trim();
      if (text.isEmpty) return;
      final random = Random.secure();
      _pendingId = List.generate(
        16,
        (_) => random.nextInt(256).toRadixString(16).padLeft(2, '0'),
      ).join();
      _messages.add({'role': 'user', 'content': text});
      _input.clear();
    }
    final id = _pendingId;
    if (id == null) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    await _saveChat();
    if (!mounted) return;
    try {
      final answer = await AssistantApi().send(
        endpoint: _endpoint!,
        accessCode: _accessCode,
        requestId: id,
        messages: _messages.length > 19
            ? _messages.sublist(_messages.length - 19)
            : List.of(_messages),
        mode: 'maritime',
      );
      if (!mounted) return;
      setState(() {
        _messages.add({'role': 'assistant', 'content': answer});
        _pendingId = null;
      });
      await _saveChat();
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _scroll.hasClients) {
          _scroll.animateTo(
            _scroll.position.maxScrollExtent,
            duration: const Duration(milliseconds: 250),
            curve: Curves.easeOut,
          );
        }
      });
    } on FormatException catch (error) {
      if (mounted) setState(() => _error = error.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => AppScaffold(
    title: 'AI Assistant',
    section: AppSection.admin,
    showHomeFab: false,
    actions: [
      IconButton(
        onPressed: _busy ? null : _history,
        icon: const Icon(Icons.history),
        tooltip: 'Recent chats',
      ),
      IconButton(
        onPressed: _busy ? null : _newChat,
        icon: const Icon(Icons.add_comment_outlined),
        tooltip: 'New chat',
      ),
    ],
    body: SizedBox.expand(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            const Text(
              'Online · Messages are sent to Google Gemini. Avoid confidential information.',
              style: TextStyle(fontSize: 12),
            ),
            Expanded(
              child: _messages.isEmpty
                  ? Center(
                      child: Text(
                        'Ask a maritime question, draft an email, or translate text.',
                      ),
                    )
                  : ListView.builder(
                      controller: _scroll,
                      itemCount: _messages.length,
                      itemBuilder: (context, index) {
                        final message = _messages[index];
                        final user = message['role'] == 'user';
                        return Card(
                          margin: EdgeInsets.only(
                            top: 8,
                            left: user ? 24 : 0,
                            right: user ? 0 : 24,
                          ),
                          child: Padding(
                            padding: const EdgeInsets.all(12),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  user ? 'You' : 'AI Assistant',
                                  style: const TextStyle(
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                                const SizedBox(height: 6),
                                SelectableText(message['content']!),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
            ),
            if (_busy) const LinearProgressIndicator(),
            if (_error != null) ...[
              Text(
                _error!,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
              if (_pendingId != null)
                TextButton(
                  onPressed: _busy ? null : () => _send(retry: true),
                  child: const Text('Retry'),
                ),
            ],
            const SizedBox(height: 8),
            Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Expanded(
                  child: TextField(
                    controller: _input,
                    enabled: !_busy && _pendingId == null,
                    minLines: 1,
                    maxLines: 5,
                    maxLength: 4000,
                    decoration: const InputDecoration(labelText: 'Message'),
                  ),
                ),
                const SizedBox(width: 8),
                IconButton.filled(
                  onPressed: _busy || _pendingId != null ? null : () => _send(),
                  tooltip: 'Send',
                  icon: const Icon(Icons.send),
                ),
              ],
            ),
          ],
        ),
      ),
    ),
  );
}
