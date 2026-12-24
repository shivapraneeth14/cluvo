import 'dart:async';
import '../utils/load_error.dart';
import 'ui/app_empty_state.dart';
import '../theme.dart';
import 'package:flutter/material.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../supabase_client.dart';
import '../models/event_message.dart';
import 'ui/app_icons.dart';
import 'ui/motion.dart';

class EventDiscussion extends StatefulWidget {
  final String eventId;
  final String? communityId;
  final bool discussionEnabled;
  final bool discussionRestricted;
  final String currentUserId;
  final bool isAdmin;

  const EventDiscussion({
    super.key,
    required this.eventId,
    this.communityId,
    required this.discussionEnabled,
    required this.discussionRestricted,
    required this.currentUserId,
    required this.isAdmin,
  });

  @override
  State<EventDiscussion> createState() => _EventDiscussionState();
}

class _EventDiscussionState extends State<EventDiscussion> {
  final TextEditingController _controller = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  List<EventMessage> _messages = [];
  bool _loading = true;
  bool _sending = false;
  // The server's answer to "may I post here, and if not why". Null = unknown;
  // the server still decides when a message is sent.
  Map<String, dynamic>? _status;
  String? _error;
  bool _scrollToBottomOnNextMessage = false;
  RealtimeChannel? _channel;
  String? _editingId;
  final Set<String> _blockedUserIds = {};
  final Map<String, ({String name, String? avatarUrl})> _profileCache = {};
  final Set<String> _pendingProfileFetches = {};

  @override
  void initState() {
    super.initState();
    _load();
    _subscribe();
  }

  @override
  void dispose() {
    _channel?.unsubscribe();
    _controller.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final messagesRes = await supabase
          .from('event_messages')
          .select('*, profiles:user_id(first_name, last_name, avatar_url)')
          .eq('event_id', widget.eventId)
          .order('created_at');
      if (!mounted) return;
      final messages = (messagesRes as List)
          .map((m) => EventMessage.fromMap(m as Map<String, dynamic>))
          .toList();
      final status = await _fetchStatus();
      final blocked = <String>{};
      try {
        final blockRes = await supabase
            .from('user_blocks')
            .select('blocked_id')
            .eq('blocker_id', widget.currentUserId);
        for (final r in (blockRes as List)) {
          final id = (r as Map<String, dynamic>)['blocked_id'] as String?;
          if (id != null) blocked.add(id);
        }
      } catch (_) {}
      setState(() {
        _messages = messages;
        for (final msg in messages) {
          if (msg.senderName != null && msg.senderName!.isNotEmpty) {
            _profileCache[msg.userId] = (
              name: msg.senderName!,
              avatarUrl: msg.senderAvatarUrl,
            );
          }
        }
        if (status != null) _status = status;
        _blockedUserIds
          ..clear()
          ..addAll(blocked);
        _loading = false;
      });
      _scrollToBottom(force: true);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = loadErrorText(e);
        _loading = false;
      });
    }
  }

  Future<Map<String, dynamic>?> _fetchStatus() async {
    try {
      final res = await supabase.rpc(
        'get_my_discussion_status',
        params: {'p_event_id': widget.eventId},
      );
      return res is Map ? Map<String, dynamic>.from(res) : null;
    } catch (_) {
      return null;
    }
  }

  void _showError(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message), backgroundColor: CluvoTheme.error),
    );
  }

  Future<void> _fetchAndHydrateProfile(String userId) async {
    if (_profileCache.containsKey(userId) ||
        _pendingProfileFetches.contains(userId)) {
      return;
    }
    _pendingProfileFetches.add(userId);
    try {
      final res = await supabase
          .from('profiles')
          .select('first_name, last_name, avatar_url')
          .eq('id', userId)
          .maybeSingle();
      if (res != null) {
        final first = (res['first_name'] as String?) ?? '';
        final last = (res['last_name'] as String?) ?? '';
        final fullName = '$first $last'.trim();
        final name = fullName.isNotEmpty ? fullName : 'Member';
        final avatar = res['avatar_url'] as String?;
        _profileCache[userId] = (name: name, avatarUrl: avatar);

        if (!mounted) return;
        setState(() {
          for (final m in _messages) {
            if (m.userId == userId &&
                (m.senderName == null ||
                    m.senderName!.isEmpty ||
                    m.senderName == 'Unknown')) {
              m.senderName = name;
              m.senderAvatarUrl = avatar;
            }
          }
        });
      }
    } catch (_) {
      // Gracefully ignore profile fetch errors; defaults will be retained
    } finally {
      _pendingProfileFetches.remove(userId);
    }
  }

  void _subscribe() {
    _channel = supabase.channel('event-discussion-${widget.eventId}');
    _channel!.onPostgresChanges(
      event: PostgresChangeEvent.insert,
      schema: 'public',
      table: 'event_messages',
      filter: PostgresChangeFilter(
        type: PostgresChangeFilterType.eq,
        column: 'event_id',
        value: widget.eventId,
      ),
      callback: (payload) {
        if (!mounted) return;
        final newRecord = payload.newRecord;
        if (newRecord.isEmpty) return;
        final msg = EventMessage.fromMap(newRecord);
        if (_blockedUserIds.contains(msg.userId)) return;

        // Prevent duplicate messages if already present
        if (_messages.any((m) => m.id == msg.id)) return;

        final cached = _profileCache[msg.userId];
        if (cached != null) {
          msg.senderName = cached.name;
          msg.senderAvatarUrl = cached.avatarUrl;
        } else {
          _fetchAndHydrateProfile(msg.userId);
        }

        final fromOwnSend = _scrollToBottomOnNextMessage;
        _scrollToBottomOnNextMessage = false;
        setState(() => _messages.add(msg));
        _scrollToBottom(force: fromOwnSend);
      },
    );
    _channel!.onPostgresChanges(
      event: PostgresChangeEvent.update,
      schema: 'public',
      table: 'event_messages',
      filter: PostgresChangeFilter(
        type: PostgresChangeFilterType.eq,
        column: 'event_id',
        value: widget.eventId,
      ),
      callback: (payload) {
        if (!mounted) return;
        final newRecord = payload.newRecord;
        if (newRecord.isEmpty) return;
        final id = newRecord['id'] as String?;
        final content = newRecord['content'] as String?;
        final updatedAtStr = newRecord['updated_at'] as String?;
        if (id == null) return;
        setState(() {
          for (final m in _messages) {
            if (m.id == id) {
              if (content != null) m.content = content;
              if (updatedAtStr != null) {
                m.updatedAt = DateTime.parse(updatedAtStr).toLocal();
              }
            }
          }
        });
      },
    );
    _channel!.onPostgresChanges(
      event: PostgresChangeEvent.delete,
      schema: 'public',
      table: 'event_messages',
      // A delete carries only the id, so it cannot be filtered by event.
      callback: (payload) {
        if (!mounted) return;
        final oldRecord = payload.oldRecord;
        final id = oldRecord['id'] as String?;
        if (id == null) return;
        setState(() {
          _messages.removeWhere((m) => m.id == id);
        });
      },
    );
    _channel!.subscribe();
  }

  /// Scrolls the chat list to the bottom only when requested explicitly (load
  /// or the user's own send) or when the user is already close to the bottom.
  /// This keeps someone reading older messages from being yanked down when a
  /// new realtime message arrives.
  void _scrollToBottom({bool force = false}) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_scrollController.hasClients) return;
      final position = _scrollController.position;
      if (!force && position.maxScrollExtent - position.pixels > 96) return;
      _scrollController.animateTo(
        position.maxScrollExtent,
        duration: const Duration(milliseconds: 200),
        curve: Curves.easeOut,
      );
    });
  }

  Future<void> _send() async {
    final text = _controller.text.trim();
    if (text.isEmpty || _sending) return;
    setState(() => _sending = true);
    try {
      await supabase.from('event_messages').insert({
        'event_id': widget.eventId,
        'user_id': widget.currentUserId,
        'content': text,
      });
      _scrollToBottomOnNextMessage = true;
      _controller.clear();
      _scrollToBottom(force: true);
    } catch (e) {
      final status = await _fetchStatus();
      if (mounted && status != null) setState(() => _status = status);
      _showError(
        e is PostgrestException && e.code == '42501'
            ? "You can't post in this discussion right now."
            : 'Your message was not sent. Please try again.',
      );
    }
    if (mounted) setState(() => _sending = false);
  }

  Future<void> _edit(EventMessage msg) async {
    _controller.text = msg.content;
    setState(() => _editingId = msg.id);
    _scrollToBottom();
  }

  Future<void> _saveEdit() async {
    final text = _controller.text.trim();
    if (text.isEmpty || _editingId == null) return;
    try {
      final changed = await supabase
          .from('event_messages')
          .update({'content': text})
          .eq('id', _editingId!)
          .select('id');
      if ((changed as List).isEmpty) throw StateError('not changed');
      final idx = _messages.indexWhere((m) => m.id == _editingId);
      if (idx != -1) {
        setState(() {
          _messages[idx].content = text;
          _messages[idx].updatedAt = DateTime.now();
        });
      }
      _controller.clear();
      setState(() => _editingId = null);
    } catch (_) {
      _showError('Your message was not changed. Please try again.');
    }
  }

  Future<void> _delete(String messageId) async {
    try {
      final deleted = await supabase
          .from('event_messages')
          .delete()
          .eq('id', messageId)
          .select('id');
      if ((deleted as List).isEmpty) throw StateError('not deleted');
      setState(() => _messages.removeWhere((m) => m.id == messageId));
    } catch (_) {
      _showError('The message was not deleted. Please try again.');
    }
  }

  void _showActions(EventMessage msg) {
    final isOwn = msg.userId == widget.currentUserId;
    final canDelete = isOwn || widget.isAdmin;
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      sheetAnimationStyle: Motion.overlay(context),
      builder: (ctx) => SafeArea(
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (isOwn)
                ListTile(
                  leading: const Icon(AppIcons.edit),
                  title: const Text('Edit'),
                  onTap: () {
                    Navigator.pop(ctx);
                    _edit(msg);
                  },
                ),
              if (canDelete)
                ListTile(
                  leading: const Icon(AppIcons.delete, color: CluvoTheme.error),
                  title: const Text(
                    'Delete',
                    style: TextStyle(color: CluvoTheme.error),
                  ),
                  onTap: () {
                    Navigator.pop(ctx);
                    _delete(msg.id);
                  },
                ),
              if (!isOwn && widget.isAdmin)
                ListTile(
                  leading: const Icon(
                    AppIcons.block,
                    color: CluvoTheme.warning,
                  ),
                  title: const Text(
                    'Restrict user',
                    style: TextStyle(color: CluvoTheme.warning),
                  ),
                  onTap: () {
                    Navigator.pop(ctx);
                    _restrictUser(msg.userId);
                  },
                ),
              if (!isOwn) ...[
                ListTile(
                  leading: const Icon(AppIcons.report, color: CluvoTheme.error),
                  title: const Text(
                    'Report',
                    style: TextStyle(color: CluvoTheme.error),
                  ),
                  onTap: () {
                    Navigator.pop(ctx);
                    _report(msg);
                  },
                ),
                ListTile(
                  leading: const Icon(AppIcons.hidden),
                  title: Text('Block ${msg.senderName ?? 'user'}'),
                  onTap: () {
                    Navigator.pop(ctx);
                    _blockUser(msg.userId);
                  },
                ),
              ],
              ListTile(
                leading: const Icon(AppIcons.close),
                title: const Text('Cancel'),
                onTap: () => Navigator.pop(ctx),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _restrictUser(String userId) async {
    const durations = {
      '24h': 'For 24 hours',
      '7d': 'For 7 days',
      '30d': 'For 30 days',
      'indefinite': 'Until I lift it',
    };
    final duration = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      sheetAnimationStyle: Motion.overlay(context),
      builder: (ctx) => SafeArea(
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Padding(
                padding: EdgeInsets.all(12),
                child: Text(
                  'Stop this person posting',
                  style: TextStyle(fontWeight: FontWeight.w600),
                ),
              ),
              for (final d in durations.entries)
                ListTile(
                  title: Text(d.value),
                  onTap: () => Navigator.pop(ctx, d.key),
                ),
              ListTile(
                leading: const Icon(AppIcons.close),
                title: const Text('Cancel'),
                onTap: () => Navigator.pop(ctx),
              ),
            ],
          ),
        ),
      ),
    );
    if (duration == null || !mounted) return;
    try {
      await supabase.rpc(
        'restrict_from_discussion',
        params: {
          'p_event_id': widget.eventId,
          'p_user_id': userId,
          'p_duration': duration,
          'p_reason': null,
        },
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('They can no longer post. Their tickets still work.'),
          backgroundColor: CluvoTheme.success,
        ),
      );
    } catch (_) {
      _showError('This person was not restricted. Please try again.');
    }
  }

  Future<void> _report(EventMessage msg) async {
    const reasons = [
      'Spam',
      'Harassment or bullying',
      'Inappropriate content',
      'Other',
    ];
    final reason = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      sheetAnimationStyle: Motion.overlay(context),
      builder: (ctx) => SafeArea(
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Padding(
                padding: EdgeInsets.all(12),
                child: Text(
                  'Report message',
                  style: TextStyle(fontWeight: FontWeight.w600),
                ),
              ),
              for (final r in reasons)
                ListTile(title: Text(r), onTap: () => Navigator.pop(ctx, r)),
              ListTile(
                leading: const Icon(AppIcons.close),
                title: const Text('Cancel'),
                onTap: () => Navigator.pop(ctx),
              ),
            ],
          ),
        ),
      ),
    );
    if (reason == null || !mounted) return;
    try {
      await supabase.from('content_reports').insert({
        'reporter_id': widget.currentUserId,
        'target_type': 'event_message',
        'target_id': msg.id,
        'reason': reason,
      });
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Thanks — your report has been submitted.'),
          backgroundColor: CluvoTheme.success,
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Could not submit report. You may have already reported this message.',
          ),
          backgroundColor: CluvoTheme.error,
        ),
      );
    }
  }

  Future<void> _blockUser(String userId) async {
    try {
      await supabase.from('user_blocks').insert({
        'blocker_id': widget.currentUserId,
        'blocked_id': userId,
      });
      if (!mounted) return;
      setState(() => _blockedUserIds.add(userId));
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('User blocked. Their messages are now hidden.'),
          backgroundColor: CluvoTheme.success,
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Could not block this user.'),
          backgroundColor: CluvoTheme.error,
        ),
      );
    }
  }

  bool get _canPost =>
      widget.discussionEnabled &&
      ((_status?['can_post'] as bool?) ??
          (!widget.discussionRestricted || widget.isAdmin));

  String get _blockedText {
    final ban = _status?['ban'];
    if (ban is Map) {
      final until = DateTime.tryParse('${ban['expires_at']}')?.toLocal();
      final when = until == null
          ? 'until the organizer lifts this'
          : 'until ${until.day}/${until.month}/${until.year} '
                '${until.hour.toString().padLeft(2, '0')}:${until.minute.toString().padLeft(2, '0')}';
      final reason = ban['reason'];
      return "You can't post here $when."
          '${reason == null ? '' : ' Reason: $reason'}'
          ' Your tickets are not affected.';
    }
    return widget.discussionRestricted
        ? 'Only the organizer can post in this discussion.'
        : 'Join the community or get a ticket to post here.';
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Center(child: CircularProgressIndicator());
    }

    if (_error != null) {
      return SingleChildScrollView(
        child: AppEmptyState(
          icon: AppIcons.offline,
          title: 'Could not load the discussion',
          body: _error!,
          actionLabel: 'Retry',
          onAction: () {
            setState(() {
              _loading = true;
              _error = null;
            });
            _load();
          },
        ),
      );
    }

    final visibleMessages = _blockedUserIds.isEmpty
        ? _messages
        : _messages.where((m) => !_blockedUserIds.contains(m.userId)).toList();

    return Column(
      children: [
        Expanded(
          child: visibleMessages.isEmpty
              ? Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 64,
                        height: 64,
                        decoration: const BoxDecoration(
                          color: CluvoTheme.lilac,
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(
                          AppIcons.chat,
                          size: 24,
                          color: CluvoTheme.plum,
                        ),
                      ),
                      const SizedBox(height: 12),
                      Text(
                        'No messages yet. Start the conversation!',
                        style: CluvoTheme.body(
                          color: CluvoTheme.muted,
                          fontSize: 14,
                        ),
                      ),
                    ],
                  ),
                )
              : ListView.builder(
                  controller: _scrollController,
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  itemCount: visibleMessages.length,
                  itemBuilder: (context, index) {
                    final msg = visibleMessages[index];
                    final isOwn = msg.userId == widget.currentUserId;
                    return _buildMessageBubble(msg, isOwn);
                  },
                ),
        ),
        if (!widget.discussionEnabled)
          Container(
            padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 16),
            decoration: BoxDecoration(
              color: CluvoTheme.white,
              border: const Border(top: BorderSide(color: CluvoTheme.line)),
            ),
            child: Row(
              children: [
                Icon(
                  AppIcons.info,
                  size: 16,
                  color: context.cluvoTextSecondary,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Discussion has not been enabled for this event.',
                    style: TextStyle(
                      color: context.cluvoTextSecondary,
                      fontSize: 14,
                    ),
                  ),
                ),
              ],
            ),
          )
        else if (!_canPost)
          Container(
            padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 16),
            decoration: BoxDecoration(
              color: CluvoTheme.white,
              border: const Border(top: BorderSide(color: CluvoTheme.line)),
            ),
            child: Row(
              children: [
                Icon(
                  AppIcons.lock,
                  size: 16,
                  color: context.cluvoTextSecondary,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    _blockedText,
                    style: TextStyle(
                      color: context.cluvoTextSecondary,
                      fontSize: 14,
                    ),
                  ),
                ),
              ],
            ),
          )
        else
          _buildInputBar(),
      ],
    );
  }

  Widget _buildMessageBubble(EventMessage msg, bool isOwn) {
    return GestureDetector(
      onLongPress: () => _showActions(msg),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          textDirection: isOwn ? TextDirection.rtl : TextDirection.ltr,
          children: [
            CircleAvatar(
              radius: 15,
              backgroundColor: CluvoTheme.lilac,
              backgroundImage: msg.senderAvatarUrl != null
                  ? CachedNetworkImageProvider(msg.senderAvatarUrl!)
                  : null,
              child: msg.senderAvatarUrl == null
                  ? Text(
                      (msg.senderName ?? 'U')[0].toUpperCase(),
                      style: CluvoTheme.body(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: CluvoTheme.plum,
                      ),
                    )
                  : null,
            ),
            const SizedBox(width: 8),
            Flexible(
              child: Column(
                crossAxisAlignment: isOwn
                    ? CrossAxisAlignment.end
                    : CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Flexible(
                        child: Text(
                          msg.senderName ?? 'Unknown',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: CluvoTheme.body(
                            fontSize: 12,
                            fontWeight: FontWeight.w500,
                            color: CluvoTheme.muted,
                            height: 1.25,
                          ),
                        ),
                      ),
                      // Same sheet as pressing and holding the message.
                      IconButton(
                        tooltip: 'Message options',
                        onPressed: () => _showActions(msg),
                        icon: const Icon(AppIcons.more, size: 18),
                        color: CluvoTheme.muted,
                        visualDensity: VisualDensity.compact,
                        constraints: const BoxConstraints(
                          minWidth: 48,
                          minHeight: 32,
                        ),
                        padding: EdgeInsets.zero,
                      ),
                    ],
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 13,
                      vertical: 9,
                    ),
                    decoration: BoxDecoration(
                      color: isOwn ? CluvoTheme.ink : CluvoTheme.white,
                      borderRadius: BorderRadius.circular(18).copyWith(
                        bottomLeft: isOwn
                            ? const Radius.circular(18)
                            : const Radius.circular(4),
                        bottomRight: isOwn
                            ? const Radius.circular(4)
                            : const Radius.circular(18),
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: isOwn
                          ? CrossAxisAlignment.end
                          : CrossAxisAlignment.start,
                      children: [
                        Text(
                          msg.content,
                          style: CluvoTheme.body(
                            fontSize: 14,
                            color: isOwn ? CluvoTheme.white : CluvoTheme.ink,
                            height: 1.4,
                          ),
                        ),
                        if (msg.updatedAt.difference(msg.createdAt).inSeconds >
                            5) ...[
                          const SizedBox(height: 2),
                          Text(
                            'edited',
                            style: CluvoTheme.body(
                              fontSize: 12,
                              color: isOwn
                                  ? CluvoTheme.white.withValues(alpha: 0.7)
                                  : CluvoTheme.muted,
                            ).copyWith(fontStyle: FontStyle.italic),
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    _formatTime(msg.createdAt),
                    style: CluvoTheme.body(
                      fontSize: 12,
                      color: CluvoTheme.muted,
                      height: 1.25,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildInputBar() {
    return Container(
      decoration: const BoxDecoration(
        color: CluvoTheme.paper,
        border: Border(top: BorderSide(color: CluvoTheme.line)),
      ),
      padding: const EdgeInsets.only(left: 12, right: 8, top: 8, bottom: 8),
      child: Row(
        children: [
          Expanded(
            child: TextField(
              controller: _controller,
              maxLines: 4,
              minLines: 1,
              textCapitalization: TextCapitalization.sentences,
              decoration: InputDecoration(
                hintText: _editingId != null
                    ? 'Edit message...'
                    : 'Type a message...',
                hintStyle: CluvoTheme.body(
                  color: CluvoTheme.muted,
                  fontSize: 14,
                ),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(CluvoTheme.radiusPill),
                  borderSide: BorderSide.none,
                ),
                filled: true,
                fillColor: CluvoTheme.white,
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 10,
                ),
              ),
              textInputAction: TextInputAction.send,
              onSubmitted: (_) => _editingId != null ? _saveEdit() : _send(),
            ),
          ),
          const SizedBox(width: 6),
          GestureDetector(
            onTap: _editingId != null ? _saveEdit : _send,
            child: Container(
              width: 42,
              height: 42,
              decoration: const BoxDecoration(
                color: CluvoTheme.ink,
                shape: BoxShape.circle,
              ),
              child: Icon(
                _editingId != null ? AppIcons.check : AppIcons.send,
                color: CluvoTheme.white,
                size: 18,
              ),
            ),
          ),
        ],
      ),
    );
  }

  String _formatTime(DateTime dt) {
    final now = DateTime.now();
    final diff = now.difference(dt);
    if (diff.inMinutes < 1) return 'Just now';
    if (diff.inMinutes < 60) return '${diff.inMinutes}m ago';
    if (diff.inHours < 24) return '${diff.inHours}h ago';
    final local = dt.toLocal();
    return '${local.day}/${local.month}/${local.year}';
  }
}
