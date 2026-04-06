// Path: lib/pages/student/viewer_page.dart
import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:video_player/video_player.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:provider/provider.dart';
import '../../providers/user_provider.dart';
import '../../services/ivs_service.dart';

class _Gift {
  final String actTypeId;
  final String emoji;
  final String name;
  final int cost;
  final Color color;

  const _Gift({
    required this.actTypeId,
    required this.emoji,
    required this.name,
    required this.cost,
    required this.color,
  });
}

const List<_Gift> _gifts = [
  _Gift(actTypeId: 'attG01', emoji: '⭐', name: 'Star',    cost: 10,  color: Color(0xFFFFC107)),
  _Gift(actTypeId: 'attG02', emoji: '❤️', name: 'Heart',   cost: 30,  color: Color(0xFFE91E63)),
  _Gift(actTypeId: 'attG03', emoji: '👑', name: 'Crown',   cost: 60,  color: Color(0xFF9C27B0)),
  _Gift(actTypeId: 'attG04', emoji: '💎', name: 'Diamond', cost: 100, color: Color(0xFF2196F3)),
];

// ✅ 正確路徑：與其他 API 同一台伺服器
const String _giftApiUrl = 'http://3.107.205.191/Research/Web/TestFYP/api/gift.php';

class ViewerPage extends StatefulWidget {
  final Channel channel;
  final String? userId;
  final String? displayName;

  const ViewerPage({
    super.key,
    required this.channel,
    this.userId,
    this.displayName,
  });

  @override
  State<ViewerPage> createState() => _ViewerPageState();
}

class _ViewerPageState extends State<ViewerPage> with WidgetsBindingObserver {
  VideoPlayerController? _videoController;
  bool _isLoading = true;
  bool _isLive = false;
  String? _errorMessage;
  bool _isMuted = false;
  bool _isInFullScreen = false;

  final TextEditingController _messageController = TextEditingController();
  bool _showChat = true;
  late final String _chatCollectionName;

  final Set<String> _localBannedUserIds = {};

  Timer? _heartbeatTimer;
  String? _presenceDocId;
  Timer? _chatRefreshTimer;

  bool _isSendingGift = false;
  OverlayEntry? _giftOverlayEntry;

  String get _userId =>
      widget.userId ?? 'guest_${DateTime.now().millisecondsSinceEpoch % 10000}';
  String get _displayName => widget.displayName ?? 'Guest';

  String get _presenceCollection =>
      'viewers_${widget.channel.chatCollectionName.replaceFirst("messages_", "")}';

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _chatCollectionName = widget.channel.chatCollectionName;
    _initPlayer();
    _listenToBans();
    _startPresence();
    _chatRefreshTimer = Timer.periodic(const Duration(minutes: 1), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.detached) {
      _removePresence();
    } else if (state == AppLifecycleState.resumed) {
      _startPresence();
    }
  }

  Future<void> _startPresence() async {
    try {
      _presenceDocId = _userId;
      await FirebaseFirestore.instance
          .collection(_presenceCollection)
          .doc(_presenceDocId)
          .set({
        'userId': _userId,
        'displayName': _displayName,
        'active': true,
        'lastSeen': FieldValue.serverTimestamp(),
        'joinedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));

      _heartbeatTimer?.cancel();
      _heartbeatTimer = Timer.periodic(const Duration(seconds: 30), (_) {
        _sendHeartbeat();
      });
    } catch (e) {
      debugPrint('❌ Presence start error: $e');
    }
  }

  Future<void> _sendHeartbeat() async {
    if (_presenceDocId == null) return;
    try {
      await FirebaseFirestore.instance
          .collection(_presenceCollection)
          .doc(_presenceDocId)
          .update({
        'lastSeen': FieldValue.serverTimestamp(),
        'active': true,
      });
    } catch (e) {
      debugPrint('⚠️ Heartbeat error: $e');
    }
  }

  Future<void> _removePresence() async {
    _heartbeatTimer?.cancel();
    _heartbeatTimer = null;
    if (_presenceDocId == null) return;
    try {
      await FirebaseFirestore.instance
          .collection(_presenceCollection)
          .doc(_presenceDocId)
          .update({
        'active': false,
        'lastSeen': FieldValue.serverTimestamp(),
      });
    } catch (e) {
      debugPrint('⚠️ Remove presence error: $e');
    }
  }

  // ============================================================
  // 禮物系統
  // ============================================================
  void _showGiftPanel() {
    final teacherId = widget.channel.teacherId ?? '';
    if (teacherId.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        content: Text('⚠️ 找不到老師資料，無法送禮'),
        backgroundColor: Colors.orange,
      ));
      return;
    }

    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (ctx) => _GiftPanel(
        gifts: _gifts,
        onGiftSelected: (gift) {
          Navigator.pop(ctx);
          _confirmAndSendGift(gift);
        },
      ),
    );
  }

  void _confirmAndSendGift(_Gift gift) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF1a1a2e),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text(
          '送出禮物',
          style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(gift.emoji, style: const TextStyle(fontSize: 56)),
            const SizedBox(height: 8),
            Text(
              gift.name,
              style: TextStyle(color: gift.color, fontSize: 20, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              decoration: BoxDecoration(color: Colors.white10, borderRadius: BorderRadius.circular(12)),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.monetization_on, color: Colors.amber, size: 18),
                  const SizedBox(width: 6),
                  Text('${gift.cost} ACoin',
                      style: const TextStyle(color: Colors.amber, fontSize: 18, fontWeight: FontWeight.bold)),
                ],
              ),
            ),
            const SizedBox(height: 12),
            Text(
              '送給 ${widget.channel.teacherName ?? widget.channel.name}',
              style: TextStyle(color: Colors.grey[400], fontSize: 13),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('取消', style: TextStyle(color: Colors.grey)),
          ),
          ElevatedButton.icon(
            icon: Text(gift.emoji),
            label: const Text('確認送出'),
            style: ElevatedButton.styleFrom(
              backgroundColor: gift.color,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            ),
            onPressed: () {
              Navigator.pop(ctx);
              _sendGift(gift);
            },
          ),
        ],
      ),
    );
  }

  Future<void> _sendGift(_Gift gift) async {
    if (_isSendingGift) return;
    setState(() => _isSendingGift = true);

    final teacherId = widget.channel.teacherId ?? '';

    try {
      final response = await http.post(
        Uri.parse(_giftApiUrl),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          'studentId':   _userId,
          'teacherId':   teacherId,
          'actTypeId':   gift.actTypeId,
          'channelName': widget.channel.name,
        }),
      );

      final result = jsonDecode(response.body);

      if (!mounted) return;

      if (result['status'] == 'success') {
        // ✅ 送禮成功：直接用回傳的新餘額更新 UI，不需要再 call API
        final newTotal = double.tryParse(result['studentNewTotal'].toString()) ?? 0.0;
        Provider.of<UserProvider>(context, listen: false).updateBalance(newTotal);

        // 聊天室廣播
        FirebaseFirestore.instance.collection(_chatCollectionName).add({
          'userId':      _userId,
          'displayName': _displayName,
          'text':        '${gift.emoji} $_displayName 送出了 ${gift.name}！',
          'timestamp':   FieldValue.serverTimestamp(),
          'isGift':      true,
        });

        // 動畫
        _showGiftAnimation(gift);

        // SnackBar
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Row(children: [
            Text(gift.emoji, style: const TextStyle(fontSize: 20)),
            const SizedBox(width: 8),
            Text('成功送出 ${gift.name}！扣除 ${gift.cost} ACoin'),
          ]),
          backgroundColor: gift.color,
          duration: const Duration(seconds: 3),
        ));

      } else if (result['status'] == 'insufficient') {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text('💰 ${result['message']}'),
          backgroundColor: Colors.orange,
          duration: const Duration(seconds: 3),
        ));
      } else {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text('❌ ${result['message'] ?? '送禮失敗'}'),
          backgroundColor: Colors.red,
          duration: const Duration(seconds: 3),
        ));
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text('❌ 網絡錯誤：$e'),
          backgroundColor: Colors.red,
        ));
      }
    } finally {
      if (mounted) setState(() => _isSendingGift = false);
    }
  }

  void _showGiftAnimation(_Gift gift) {
    _giftOverlayEntry?.remove();
    _giftOverlayEntry = OverlayEntry(
      builder: (ctx) => _GiftAnimationOverlay(
        gift: gift,
        teacherName: widget.channel.teacherName ?? widget.channel.name,
        onDone: () {
          _giftOverlayEntry?.remove();
          _giftOverlayEntry = null;
        },
      ),
    );
    Overlay.of(context).insert(_giftOverlayEntry!);
  }

  void _listenToBans() {
    FirebaseFirestore.instance.collection('chat_bans').snapshots().listen((snapshot) {
      if (!mounted) return;
      final now = DateTime.now();
      final bannedIds = <String>{};
      for (final doc in snapshot.docs) {
        final data = doc.data();
        if (data['chatCollection'] != _chatCollectionName) continue;
        final bannedUntil = (data['bannedUntil'] as Timestamp?)?.toDate();
        final userId = data['userId'] ?? '';
        if (bannedUntil != null && now.isBefore(bannedUntil) && userId.isNotEmpty) {
          bannedIds.add(userId);
        }
      }
      setState(() {
        _localBannedUserIds.clear();
        _localBannedUserIds.addAll(bannedIds);
      });
    });
  }

  Future<void> _initPlayer() async {
    setState(() { _isLoading = true; _errorMessage = null; });
    try {
      _videoController?.dispose();
      _videoController = null;
      if (widget.channel.playbackUrl.isEmpty) throw Exception('No playback URL');
      final controller = VideoPlayerController.networkUrl(Uri.parse(widget.channel.playbackUrl));
      await controller.initialize();
      controller.play();
      controller.setVolume(_isMuted ? 0 : 1);
      _videoController = controller;
      if (mounted) setState(() { _isLoading = false; _isLive = true; });
    } catch (e) {
      if (mounted) setState(() { _isLoading = false; _isLive = false; _errorMessage = '主播未開播'; });
    }
  }

  Future<void> _safeRefresh() async {
    if (_isInFullScreen) {
      _isInFullScreen = false;
      Navigator.of(context).pop();
      await Future.delayed(const Duration(milliseconds: 300));
    }
    await _initPlayer();
  }

  void _toggleMute() {
    setState(() {
      _isMuted = !_isMuted;
      _videoController?.setVolume(_isMuted ? 0 : 1);
    });
  }

  void _enterFullScreen() {
    if (_videoController == null || !_isLive) return;
    _isInFullScreen = true;
    SystemChrome.setPreferredOrientations([DeviceOrientation.landscapeLeft, DeviceOrientation.landscapeRight]);
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
    Navigator.of(context).push(MaterialPageRoute(
      builder: (_) => _FullScreenPlayer(
        videoController: _videoController!,
        isMuted: _isMuted,
        onToggleMute: _toggleMute,
        onRefresh: _safeRefresh,
        channelName: widget.channel.teacherName ?? widget.channel.name,
      ),
    )).then((_) {
      _isInFullScreen = false;
      SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp, DeviceOrientation.portraitDown]);
      SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
      if (mounted) setState(() {});
    });
  }

  void _sendMessage() async {
    if (_messageController.text.trim().isEmpty) return;
    final now = DateTime.now();
    final myId = _userId;

    try {
      final chatBanDoc = await FirebaseFirestore.instance
          .collection('chat_bans')
          .doc('${_chatCollectionName}_$myId')
          .get();
      if (chatBanDoc.exists) {
        final bannedUntil = (chatBanDoc['bannedUntil'] as Timestamp).toDate();
        if (now.isBefore(bannedUntil)) {
          final remaining = bannedUntil.difference(now);
          if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content: Text('⛔ 你在此聊天室被禁言，還剩 ${remaining.inMinutes}分${remaining.inSeconds % 60}秒'),
            backgroundColor: Colors.orange,
          ));
          return;
        }
      }
    } catch (_) {}

    try {
      final banDoc = await FirebaseFirestore.instance.collection('banned_users').doc(myId).get();
      if (banDoc.exists) {
        final data = banDoc.data() as Map<String, dynamic>;
        final bannedUntilRaw = data['bannedUntil'];
        if (bannedUntilRaw == null) {
          if (mounted) ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text('⛔ 你已被管理員永久禁言'), backgroundColor: Colors.red));
          return;
        }
        final bannedUntil = (bannedUntilRaw as Timestamp).toDate();
        if (now.isBefore(bannedUntil)) {
          final remaining = bannedUntil.difference(now);
          if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content: Text('⛔ 你已被管理員禁言，還剩 ${remaining.inDays}天${remaining.inHours % 24}小時'),
            backgroundColor: Colors.red,
          ));
          return;
        }
      }
    } catch (_) {}

    FirebaseFirestore.instance.collection(_chatCollectionName).add({
      'userId': _userId,
      'displayName': _displayName,
      'text': _messageController.text.trim(),
      'timestamp': FieldValue.serverTimestamp(),
    });
    _messageController.clear();
  }

  void _reportMessage(Map<String, dynamic> messageData, String messageDocId) {
    final reportedUserId = messageData['userId'] ?? '';
    final reportedDisplayName = messageData['displayName'] ?? 'Unknown';
    final reportedText = messageData['text'] ?? '';
    if (reportedUserId.isEmpty) return;

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF1a1a2e),
        title: const Row(children: [
          Icon(Icons.flag, color: Colors.orange),
          SizedBox(width: 8),
          Text('檢舉留言', style: TextStyle(color: Colors.white)),
        ]),
        content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('被檢舉用戶：$reportedDisplayName',
              style: const TextStyle(color: Colors.orange, fontWeight: FontWeight.bold)),
          Text('帳號 ID：$reportedUserId', style: TextStyle(color: Colors.grey[500], fontSize: 11)),
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(color: Colors.black38, borderRadius: BorderRadius.circular(8)),
            child: Text('"$reportedText"', style: const TextStyle(color: Colors.white70, fontSize: 13)),
          ),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('取消', style: TextStyle(color: Colors.grey))),
          ElevatedButton.icon(
            icon: const Icon(Icons.flag, size: 16),
            label: const Text('確認檢舉'),
            style: ElevatedButton.styleFrom(backgroundColor: Colors.orange, foregroundColor: Colors.white),
            onPressed: () async {
              Navigator.pop(ctx);
              final bannedUntil = DateTime.now().add(const Duration(minutes: 30));
              await FirebaseFirestore.instance
                  .collection('chat_bans')
                  .doc('${_chatCollectionName}_$reportedUserId')
                  .set({
                'userId': reportedUserId,
                'displayName': reportedDisplayName,
                'chatCollection': _chatCollectionName,
                'channelName': widget.channel.name,
                'bannedUntil': Timestamp.fromDate(bannedUntil),
                'bannedAt': FieldValue.serverTimestamp(),
                'bannedByUserId': _userId,
                'bannedByDisplayName': _displayName,
                'type': 'user_report',
              });
              setState(() => _localBannedUserIds.add(reportedUserId));
              await FirebaseFirestore.instance.collection('reports').add({
                'reportedUserId': reportedUserId,
                'reportedDisplayName': reportedDisplayName,
                'reportedText': reportedText,
                'reportedByUserId': _userId,
                'reportedByDisplayName': _displayName,
                'chatCollection': _chatCollectionName,
                'channelName': widget.channel.name,
                'messageId': messageDocId,
                'timestamp': FieldValue.serverTimestamp(),
                'status': 'pending',
              });
              if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                content: Text('✅ 已檢舉 $reportedDisplayName'),
                backgroundColor: Colors.orange,
              ));
            },
          ),
        ],
      ),
    );
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _removePresence();
    _chatRefreshTimer?.cancel();
    _giftOverlayEntry?.remove();
    _videoController?.dispose();
    _messageController.dispose();
    SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp, DeviceOrientation.portraitDown]);
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        iconTheme: const IconThemeData(color: Colors.white),
        title: Row(children: [
          if (_isLive) ...[
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(color: Colors.red, borderRadius: BorderRadius.circular(4)),
              child: const Row(mainAxisSize: MainAxisSize.min, children: [
                Icon(Icons.circle, size: 8, color: Colors.white),
                SizedBox(width: 4),
                Text('LIVE', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Colors.white)),
              ]),
            ),
            const SizedBox(width: 12),
          ],
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(widget.channel.name,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: Colors.white, fontSize: 16)),
              if (widget.channel.teacherName != null)
                Text(widget.channel.teacherName!, style: TextStyle(color: Colors.grey[400], fontSize: 12)),
            ]),
          ),
        ]),
        actions: [
          StreamBuilder<QuerySnapshot>(
            stream: FirebaseFirestore.instance
                .collection(_presenceCollection)
                .where('active', isEqualTo: true)
                .snapshots(),
            builder: (context, snapshot) {
              final count = snapshot.data?.docs.length ?? 0;
              return Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                margin: const EdgeInsets.only(right: 4),
                decoration: BoxDecoration(
                    color: Colors.white.withOpacity(0.1), borderRadius: BorderRadius.circular(12)),
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  Icon(Icons.visibility, size: 14, color: Colors.green[300]),
                  const SizedBox(width: 4),
                  Text('$count',
                      style: TextStyle(color: Colors.green[300], fontSize: 12, fontWeight: FontWeight.bold)),
                ]),
              );
            },
          ),
          IconButton(
            icon: Icon(_showChat ? Icons.chat : Icons.chat_bubble_outline, color: Colors.white),
            onPressed: () => setState(() => _showChat = !_showChat),
          ),
        ],
      ),
      body: Column(children: [
        AspectRatio(aspectRatio: 16 / 9, child: _buildPlayer()),
        Expanded(child: _showChat ? _buildChatRoom() : _buildStreamerInfo()),
      ]),
    );
  }

  Widget _buildPlayer() {
    if (_isLoading) {
      return Container(
          color: Colors.black,
          child: const Center(
              child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
            CircularProgressIndicator(color: Colors.white),
            SizedBox(height: 12),
            Text('載入中...', style: TextStyle(color: Colors.white70)),
          ])));
    }
    if (_errorMessage != null || !_isLive || _videoController == null) {
      return Container(
          color: Colors.black,
          child: Center(
              child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
            Icon(Icons.tv_off, size: 48, color: Colors.grey[600]),
            const SizedBox(height: 12),
            Text(_errorMessage ?? '主播未開播', style: TextStyle(color: Colors.grey[400], fontSize: 16)),
            const SizedBox(height: 16),
            ElevatedButton.icon(
              onPressed: _initPlayer,
              icon: const Icon(Icons.refresh, size: 18),
              label: const Text('重試'),
              style: ElevatedButton.styleFrom(backgroundColor: Colors.deepPurple, foregroundColor: Colors.white),
            ),
          ])));
    }

    return Stack(children: [
      Positioned.fill(child: VideoPlayer(_videoController!)),
      Positioned(
          left: 0,
          right: 0,
          bottom: 0,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            decoration: BoxDecoration(
                gradient: LinearGradient(
                    begin: Alignment.bottomCenter,
                    end: Alignment.topCenter,
                    colors: [Colors.black.withOpacity(0.6), Colors.transparent])),
            child: Row(children: [
              _playerIconButton(Icons.refresh, _initPlayer),
              const SizedBox(width: 4),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(color: Colors.red, borderRadius: BorderRadius.circular(3)),
                child: const Text('LIVE',
                    style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: Colors.white)),
              ),
              const Spacer(),
              _playerIconButton(_isMuted ? Icons.volume_off : Icons.volume_up, _toggleMute),
              _playerIconButton(Icons.fullscreen, _enterFullScreen),
            ]),
          )),
    ]);
  }

  Widget _playerIconButton(IconData icon, VoidCallback onTap) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(6),
        margin: const EdgeInsets.symmetric(horizontal: 2),
        decoration: BoxDecoration(
            color: Colors.black.withOpacity(0.35), borderRadius: BorderRadius.circular(6)),
        child: Icon(icon, color: Colors.white, size: 20),
      ),
    );
  }

  bool _isTeacherMessage(String userId, String displayName) {
    if (widget.channel.teacherId != null &&
        widget.channel.teacherId!.isNotEmpty &&
        userId == widget.channel.teacherId) return true;
    if (userId.startsWith('TEACHER_') ||
        displayName.startsWith('主播_') ||
        displayName.startsWith('Streamer_')) return true;
    return false;
  }

  String _getChatDisplayName(String userId, String displayName) {
    if (_isTeacherMessage(userId, displayName)) {
      return widget.channel.teacherName?.isNotEmpty == true
          ? widget.channel.teacherName!
          : 'Live Streamer';
    }
    return displayName;
  }

  Widget _buildChatRoom() {
    return Container(
      color: const Color(0xFF1a1a2e),
      child: Column(children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          decoration: BoxDecoration(
            color: Colors.black.withOpacity(0.3),
            border: const Border(bottom: BorderSide(color: Colors.white12, width: 0.5)),
          ),
          child: Row(children: [
            const Icon(Icons.chat_bubble, size: 16, color: Colors.white54),
            const SizedBox(width: 8),
            const Text('聊天室',
                style: TextStyle(color: Colors.white70, fontWeight: FontWeight.bold, fontSize: 14)),
            const Spacer(),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(
                  color: Colors.deepPurple.withOpacity(0.3), borderRadius: BorderRadius.circular(10)),
              child: Text('👤 $_displayName', style: const TextStyle(color: Colors.white70, fontSize: 11)),
            ),
          ]),
        ),
        Expanded(
          child: StreamBuilder<QuerySnapshot>(
            stream: FirebaseFirestore.instance
                .collection(_chatCollectionName)
                .orderBy('timestamp', descending: false)
                .limitToLast(50)
                .snapshots(),
            builder: (context, snapshot) {
              if (snapshot.hasError)
                return Center(child: Text('聊天室載入失敗', style: TextStyle(color: Colors.grey[500])));
              if (snapshot.connectionState == ConnectionState.waiting)
                return const Center(child: CircularProgressIndicator(color: Colors.white54));
              if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
                return Center(child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                  Icon(Icons.chat_bubble_outline, color: Colors.grey[700], size: 40),
                  const SizedBox(height: 12),
                  Text('說點什麼吧！', style: TextStyle(color: Colors.grey[500])),
                ]));
              }

              final thirtyMinsAgo = DateTime.now().subtract(const Duration(minutes: 30));
              final messages = snapshot.data!.docs.where((doc) {
                final data = doc.data() as Map<String, dynamic>;
                final timestamp = data['timestamp'] as Timestamp?;
                if (timestamp == null) return true;
                return timestamp.toDate().isAfter(thirtyMinsAgo);
              }).toList();

              if (messages.isEmpty) {
                return Center(child: Text('還沒有最新消息', style: TextStyle(color: Colors.grey[500])));
              }

              return ListView.builder(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                itemCount: messages.length,
                itemBuilder: (context, index) {
                  final doc = messages[index];
                  final data = doc.data() as Map<String, dynamic>;
                  final text = data['text'] ?? '';
                  final userId = data['userId'] ?? '';
                  final rawDisplayName = data['displayName'] ?? userId;
                  final isMe = userId == _userId;
                  final isStreamer = _isTeacherMessage(userId, rawDisplayName);
                  final isGift = data['isGift'] == true;

                  if (_localBannedUserIds.contains(userId)) return const SizedBox.shrink();
                  final chatName = _getChatDisplayName(userId, rawDisplayName);

                  if (isGift) {
                    return Container(
                      margin: const EdgeInsets.symmetric(vertical: 4),
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                      decoration: BoxDecoration(
                        gradient: LinearGradient(colors: [
                          Colors.amber.withOpacity(0.2),
                          Colors.orange.withOpacity(0.1)
                        ]),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: Colors.amber.withOpacity(0.3)),
                      ),
                      child: Text(text,
                          style: const TextStyle(
                              color: Colors.amber, fontSize: 13, fontWeight: FontWeight.bold)),
                    );
                  }

                  return Padding(
                    padding: const EdgeInsets.symmetric(vertical: 3),
                    child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      if (!isMe && !isStreamer)
                        GestureDetector(
                          onTap: () => _reportMessage(data, doc.id),
                          child: Padding(
                              padding: const EdgeInsets.only(right: 6, top: 2),
                              child: Icon(Icons.flag, size: 14, color: Colors.orange[300])),
                        ),
                      if (isStreamer) _badge('主播', Colors.red) else if (isMe) _badge('我', Colors.amber),
                      Text('$chatName: ',
                          style: TextStyle(
                            color: isStreamer
                                ? Colors.red[300]
                                : isMe
                                    ? Colors.amber
                                    : Colors.deepPurple[200],
                            fontWeight: FontWeight.bold,
                            fontSize: 13,
                          )),
                      Expanded(child: Text(text, style: const TextStyle(color: Colors.white, fontSize: 13))),
                    ]),
                  );
                },
              );
            },
          ),
        ),
        Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: Colors.black.withOpacity(0.5),
            border: const Border(top: BorderSide(color: Colors.white12, width: 0.5)),
          ),
          child: SafeArea(
            top: false,
            child: Row(children: [
              GestureDetector(
                onTap: _isSendingGift ? null : _showGiftPanel,
                child: Container(
                  padding: const EdgeInsets.all(10),
                  margin: const EdgeInsets.only(right: 8),
                  decoration: BoxDecoration(
                    color: _isSendingGift ? Colors.grey[800] : Colors.amber.withOpacity(0.2),
                    shape: BoxShape.circle,
                    border: Border.all(color: Colors.amber.withOpacity(0.5)),
                  ),
                  child: _isSendingGift
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(color: Colors.amber, strokeWidth: 2))
                      : const Text('🎁', style: TextStyle(fontSize: 20)),
                ),
              ),
              Expanded(
                child: TextField(
                  controller: _messageController,
                  style: const TextStyle(color: Colors.white, fontSize: 14),
                  decoration: InputDecoration(
                    hintText: '說點什麼...',
                    hintStyle: TextStyle(color: Colors.grey[600]),
                    filled: true,
                    fillColor: Colors.grey[900],
                    contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                    border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(24), borderSide: BorderSide.none),
                  ),
                  onSubmitted: (_) => _sendMessage(),
                ),
              ),
              const SizedBox(width: 8),
              GestureDetector(
                onTap: _sendMessage,
                child: Container(
                  padding: const EdgeInsets.all(10),
                  decoration: const BoxDecoration(color: Colors.deepPurple, shape: BoxShape.circle),
                  child: const Icon(Icons.send, color: Colors.white, size: 20),
                ),
              ),
            ]),
          ),
        ),
      ]),
    );
  }

  Widget _badge(String label, Color color) {
    return Container(
      margin: const EdgeInsets.only(right: 6),
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
      decoration: BoxDecoration(color: color.withOpacity(0.3), borderRadius: BorderRadius.circular(3)),
      child: Text(label, style: TextStyle(color: color, fontSize: 9, fontWeight: FontWeight.bold)),
    );
  }

  Widget _buildStreamerInfo() {
    return Container(
      color: const Color(0xFF1a1a2e),
      padding: const EdgeInsets.all(24),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          CircleAvatar(
            radius: 24,
            backgroundColor: Colors.deepPurple,
            child: Text(
              (widget.channel.teacherName ?? widget.channel.name).isNotEmpty
                  ? (widget.channel.teacherName ?? widget.channel.name)[0].toUpperCase()
                  : '?',
              style: const TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.bold),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(widget.channel.teacherName ?? widget.channel.name,
                style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold)),
            Text(_isLive ? '🔴 直播中' : '⚪ 未開播',
                style: TextStyle(color: _isLive ? Colors.green : Colors.grey[500], fontSize: 14)),
          ])),
        ]),
      ]),
    );
  }
}

// ============================================================
// 禮物選擇面板
// ============================================================
class _GiftPanel extends StatelessWidget {
  final List<_Gift> gifts;
  final void Function(_Gift) onGiftSelected;

  const _GiftPanel({required this.gifts, required this.onGiftSelected});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: const BoxDecoration(
        color: Color(0xFF1a1a2e),
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        Container(
            width: 40,
            height: 4,
            margin: const EdgeInsets.only(bottom: 16),
            decoration: BoxDecoration(color: Colors.white24, borderRadius: BorderRadius.circular(2))),
        const Text('送出禮物 🎁',
            style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold)),
        const SizedBox(height: 8),
        const Text('為你喜歡的直播主送上心意！', style: TextStyle(color: Colors.white54, fontSize: 13)),
        const SizedBox(height: 20),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
          children:
              gifts.map((gift) => _GiftItem(gift: gift, onTap: () => onGiftSelected(gift))).toList(),
        ),
        const SizedBox(height: 16),
      ]),
    );
  }
}

class _GiftItem extends StatelessWidget {
  final _Gift gift;
  final VoidCallback onTap;

  const _GiftItem({required this.gift, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        Container(
          width: 72,
          height: 72,
          decoration: BoxDecoration(
            color: gift.color.withOpacity(0.15),
            shape: BoxShape.circle,
            border: Border.all(color: gift.color.withOpacity(0.5), width: 2),
          ),
          child: Center(child: Text(gift.emoji, style: const TextStyle(fontSize: 32))),
        ),
        const SizedBox(height: 8),
        Text(gift.name,
            style: const TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.bold)),
        const SizedBox(height: 4),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
          decoration:
              BoxDecoration(color: Colors.amber.withOpacity(0.2), borderRadius: BorderRadius.circular(10)),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            const Icon(Icons.monetization_on, color: Colors.amber, size: 12),
            const SizedBox(width: 3),
            Text('${gift.cost}',
                style: const TextStyle(color: Colors.amber, fontSize: 12, fontWeight: FontWeight.bold)),
          ]),
        ),
      ]),
    );
  }
}

// ============================================================
// 禮物動畫
// ============================================================
class _GiftAnimationOverlay extends StatefulWidget {
  final _Gift gift;
  final String teacherName;
  final VoidCallback onDone;

  const _GiftAnimationOverlay(
      {required this.gift, required this.teacherName, required this.onDone});

  @override
  State<_GiftAnimationOverlay> createState() => _GiftAnimationOverlayState();
}

class _GiftAnimationOverlayState extends State<_GiftAnimationOverlay>
    with SingleTickerProviderStateMixin {
  late AnimationController _ctrl;
  late Animation<double> _scale;
  late Animation<double> _opacity;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(vsync: this, duration: const Duration(milliseconds: 2500));
    _scale = TweenSequence([
      TweenSequenceItem(
          tween: Tween(begin: 0.5, end: 1.2).chain(CurveTween(curve: Curves.elasticOut)), weight: 60),
      TweenSequenceItem(tween: Tween(begin: 1.2, end: 1.0), weight: 20),
      TweenSequenceItem(tween: Tween(begin: 1.0, end: 0.8), weight: 20),
    ]).animate(_ctrl);
    _opacity = TweenSequence([
      TweenSequenceItem(tween: Tween(begin: 0.0, end: 1.0), weight: 20),
      TweenSequenceItem(tween: Tween(begin: 1.0, end: 1.0), weight: 60),
      TweenSequenceItem(tween: Tween(begin: 1.0, end: 0.0), weight: 20),
    ]).animate(_ctrl);
    _ctrl.forward().then((_) => widget.onDone());
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Positioned(
      left: 0, right: 0, top: 100, bottom: 0,
      child: IgnorePointer(
        child: AnimatedBuilder(
          animation: _ctrl,
          builder: (_, __) => Opacity(
            opacity: _opacity.value,
            child: Transform.scale(
              scale: _scale.value,
              child: Center(
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(colors: [
                      widget.gift.color.withOpacity(0.85),
                      widget.gift.color.withOpacity(0.6)
                    ]),
                    borderRadius: BorderRadius.circular(20),
                    boxShadow: [
                      BoxShadow(
                          color: widget.gift.color.withOpacity(0.5), blurRadius: 20, spreadRadius: 5)
                    ],
                  ),
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                    Text(widget.gift.emoji, style: const TextStyle(fontSize: 60)),
                    const SizedBox(height: 8),
                    Text(widget.gift.name,
                        style: const TextStyle(
                            color: Colors.white, fontSize: 22, fontWeight: FontWeight.bold)),
                    const SizedBox(height: 4),
                    Text('送給 ${widget.teacherName}',
                        style: const TextStyle(color: Colors.white70, fontSize: 14)),
                    const SizedBox(height: 4),
                    Row(mainAxisSize: MainAxisSize.min, children: [
                      const Icon(Icons.monetization_on, color: Colors.amber, size: 16),
                      const SizedBox(width: 4),
                      Text('${widget.gift.cost} ACoin',
                          style: const TextStyle(
                              color: Colors.amber, fontSize: 15, fontWeight: FontWeight.bold)),
                    ]),
                  ]),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// ============================================================
// 全螢幕播放器
// ============================================================
class _FullScreenPlayer extends StatefulWidget {
  final VideoPlayerController videoController;
  final bool isMuted;
  final VoidCallback onToggleMute;
  final Future<void> Function() onRefresh;
  final String channelName;

  const _FullScreenPlayer({
    required this.videoController,
    required this.isMuted,
    required this.onToggleMute,
    required this.onRefresh,
    required this.channelName,
  });

  @override
  State<_FullScreenPlayer> createState() => _FullScreenPlayerState();
}

class _FullScreenPlayerState extends State<_FullScreenPlayer> {
  bool _showControls = true;
  late bool _muted;

  @override
  void initState() {
    super.initState();
    _muted = widget.isMuted;
    _scheduleHideControls();
  }

  void _scheduleHideControls() {
    Future.delayed(const Duration(seconds: 3), () {
      if (mounted) setState(() => _showControls = false);
    });
  }

  void _onTapVideo() {
    setState(() => _showControls = !_showControls);
    if (_showControls) _scheduleHideControls();
  }

  void _toggleMute() {
    setState(() => _muted = !_muted);
    widget.onToggleMute();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      body: GestureDetector(
        onTap: _onTapVideo,
        child: Stack(fit: StackFit.expand, children: [
          Center(
              child: AspectRatio(
                  aspectRatio: widget.videoController.value.aspectRatio,
                  child: VideoPlayer(widget.videoController))),
          if (_showControls) ...[
            Positioned(
                top: 0,
                left: 0,
                right: 0,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                  decoration: BoxDecoration(
                      gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [Colors.black.withOpacity(0.7), Colors.transparent])),
                  child: SafeArea(
                      bottom: false,
                      child: Row(children: [
                        GestureDetector(
                            onTap: () => Navigator.of(context).pop(),
                            child: const Icon(Icons.arrow_back, color: Colors.white, size: 24)),
                        const SizedBox(width: 12),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                          decoration:
                              BoxDecoration(color: Colors.red, borderRadius: BorderRadius.circular(4)),
                          child: const Text('LIVE',
                              style: TextStyle(
                                  fontSize: 11, fontWeight: FontWeight.bold, color: Colors.white)),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                            child: Text(widget.channelName,
                                style: const TextStyle(color: Colors.white, fontSize: 15),
                                overflow: TextOverflow.ellipsis)),
                      ])),
                )),
            Positioned(
                bottom: 0,
                left: 0,
                right: 0,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                  decoration: BoxDecoration(
                      gradient: LinearGradient(
                          begin: Alignment.bottomCenter,
                          end: Alignment.topCenter,
                          colors: [Colors.black.withOpacity(0.7), Colors.transparent])),
                  child: SafeArea(
                      top: false,
                      child: Row(children: [
                        _controlButton(Icons.refresh, widget.onRefresh),
                        const Spacer(),
                        _controlButton(_muted ? Icons.volume_off : Icons.volume_up, _toggleMute),
                        const SizedBox(width: 12),
                        _controlButton(Icons.fullscreen_exit, () => Navigator.of(context).pop()),
                      ])),
                )),
          ],
        ]),
      ),
    );
  }

  Widget _controlButton(IconData icon, VoidCallback onTap) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
            color: Colors.black.withOpacity(0.4), borderRadius: BorderRadius.circular(8)),
        child: Icon(icon, color: Colors.white, size: 22),
      ),
    );
  }
}