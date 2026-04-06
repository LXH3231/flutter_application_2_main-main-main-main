// Path: lib/pages/teacher/teacher_home.dart

import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../config/database.dart';
import '../../providers/language_provider.dart';
import '../../models/member_model.dart';
import '../../services/local_storage.dart';
import '../../services/channel_service.dart';

import '../common/profile_page.dart';
import 'create_course_page.dart';
import 'course_management.dart';
import 'teacher_income_page.dart';

class TeacherHomePage extends StatefulWidget {
  const TeacherHomePage({super.key});

  @override
  State<TeacherHomePage> createState() => _TeacherHomePageState();
}

class _TeacherHomePageState extends State<TeacherHomePage> {
  int _currentIndex = 0;
  TeacherProfile? _profile;

  TeacherChannel? _channel;
  bool _isLoadingChannel = true;
  bool _isCreatingChannel = false;
  bool _isVerifying = false;
  String? _channelError;

  List _announcements = [];
  bool _isLoadingNews = true;
  static const String _annUrl =
      '${DatabaseConfig.baseUrl}${DatabaseConfig.projectPath}/api/get_announcements.php';

  static const String _mediaPipeBaseUrl =
      'https://d2kry3pmi7k9be.cloudfront.net/MediaPipe.html';

  final List<Widget> _pages = [
    const SizedBox(),
    const CourseManagementPage(),
  ];

  @override
  void initState() {
    super.initState();
    _loadData();
    _loadAnnouncements();
  }

  Future<void> _loadAnnouncements() async {
    try {
      final resp = await http.get(Uri.parse(_annUrl));
      if (resp.statusCode == 200) {
        final data = jsonDecode(resp.body);
        if (mounted && data['success'] == true) {
          setState(() {
            _announcements = data['announcements'] ?? [];
            _isLoadingNews = false;
          });
          return;
        }
      }
    } catch (_) {}
    if (mounted) setState(() => _isLoadingNews = false);
  }

  void _loadData() async {
    final info = await LocalStorage.getUserInfo();
    if (mounted) {
      setState(() {
        _profile = TeacherProfile(
          mId: info['mId'] ?? '',
          fName: info['fName'] ?? 'Teacher',
          nName: info['nName'] ?? '',
          email: info['email'] ?? '',
          mType: 'TEACHER',
          address: info['address'] ?? 'N/A',
          tel: int.tryParse(info['tel']?.toString() ?? '0') ?? 0,
        );
      });
      _loadChannelFromFirestore(info['mId'] ?? '');
    }
  }

  Future<void> _loadChannelFromFirestore(String mId) async {
    if (mId.isEmpty) {
      setState(() { _isLoadingChannel = false; _channelError = 'Missing teacher ID'; });
      return;
    }
    setState(() { _isLoadingChannel = true; _channelError = null; });
    try {
      final channel = await ChannelService.getTeacherChannel(mId);
      if (mounted) setState(() { _channel = channel; _isLoadingChannel = false; });
    } catch (e) {
      if (mounted) setState(() { _isLoadingChannel = false; _channelError = e.toString(); });
    }
  }

  Future<TeacherChannel?> _verifyAndGetChannel() async {
    if (_profile == null) return null;
    setState(() { _isVerifying = true; _channelError = null; });
    try {
      final channel = await ChannelService.getVerifiedChannel(_profile!.mId, _profile!.fName);
      if (mounted) setState(() { _channel = channel; _isVerifying = false; });
      return channel;
    } catch (e) {
      if (mounted) setState(() { _isVerifying = false; _channelError = e.toString(); });
      return null;
    }
  }

  Future<void> _createOrGetChannel() async {
    if (_profile == null) return;
    setState(() { _isCreatingChannel = true; _channelError = null; });
    try {
      final channel = await ChannelService.getOrCreateChannel(_profile!.mId, _profile!.fName);
      if (mounted) {
        setState(() { _channel = channel; _isCreatingChannel = false; });
        if (channel != null) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Channel is ready!', style: TextStyle(color: Colors.white)), backgroundColor: Color(0xFF4CAF50)),
          );
        }
      }
    } catch (e) {
      if (mounted) {
        setState(() { _isCreatingChannel = false; _channelError = e.toString(); });
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Error: $e', style: const TextStyle(color: Colors.white)), backgroundColor: Colors.red));
      }
    }
  }

  Future<void> _launchLive() async {
    if (_profile == null) return;
    setState(() => _isVerifying = true);
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Row(children: [
          SizedBox(width: 20, height: 20, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2)),
          SizedBox(width: 12),
          Text('Verifying channel...', style: TextStyle(color: Colors.white)),
        ]),
        backgroundColor: Color(0xFF6366F1),
        duration: Duration(seconds: 10),
      ),
    );
    try {
      final channel = await _verifyAndGetChannel();
      ScaffoldMessenger.of(context).hideCurrentSnackBar();
      if (channel == null) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Cannot get channel: ${_channelError ?? "Unknown error"}', style: const TextStyle(color: Colors.white)), backgroundColor: Colors.red));
        return;
      }
      await ChannelService.updateLastLiveTime(_profile!.mId);
      final uri = Uri.parse(_mediaPipeBaseUrl).replace(queryParameters: {
        'channelId': _profile!.mId,
        'ingestServer': channel.ingestServer,
        'streamKey': channel.streamKey,
        'playbackUrl': channel.playbackUrl,
        'teacherName': _profile!.fName,
      });
      if (!await launchUrl(uri, mode: LaunchMode.externalApplication)) {
        if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Unable to open live page', style: TextStyle(color: Colors.white)), backgroundColor: Colors.red));
      }
    } catch (e) {
      ScaffoldMessenger.of(context).hideCurrentSnackBar();
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Launch failed: $e', style: const TextStyle(color: Colors.white)), backgroundColor: Colors.red));
    }
  }

  Future<void> _forceRecreateChannel() async {
    if (_profile == null) return;
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text('Recreate Channel?'),
        content: const Text('This will delete your existing channel and create a new one.\n\nOld playback URLs will no longer work.\n\nAre you sure?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
          TextButton(onPressed: () => Navigator.pop(context, true), style: TextButton.styleFrom(foregroundColor: Colors.red), child: const Text('Recreate')),
        ],
      ),
    );
    if (confirm != true) return;
    setState(() { _isCreatingChannel = true; _channelError = null; });
    try {
      final channel = await ChannelService.forceRecreateChannel(_profile!.mId, _profile!.fName);
      if (mounted) {
        setState(() { _channel = channel; _isCreatingChannel = false; });
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('New channel created!', style: TextStyle(color: Colors.white)), backgroundColor: Color(0xFF4CAF50)));
      }
    } catch (e) {
      if (mounted) {
        setState(() { _isCreatingChannel = false; _channelError = e.toString(); });
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Creation failed: $e', style: const TextStyle(color: Colors.white)), backgroundColor: Colors.red));
      }
    }
  }

  Future<void> _refreshAll() async {
    await Future.wait([
      if (_profile != null) _loadChannelFromFirestore(_profile!.mId),
      _loadAnnouncements(),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final lang = Provider.of<LanguageProvider>(context);
    Widget content = _profile == null
        ? const Center(child: CircularProgressIndicator(color: Color(0xFF6366F1)))
        : (_currentIndex == 0 ? _buildDashboard(lang) : _pages[_currentIndex]);

    return Scaffold(
      backgroundColor: const Color(0xFFF4F7FE),
      body: content,
      bottomNavigationBar: NavigationBar(
        selectedIndex: _currentIndex,
        onDestinationSelected: (i) => setState(() => _currentIndex = i),
        backgroundColor: Colors.white,
        elevation: 10,
        indicatorColor: const Color(0xFF6366F1).withOpacity(0.2),
        destinations: const [
          NavigationDestination(icon: Icon(Icons.dashboard_outlined), selectedIcon: Icon(Icons.dashboard, color: Color(0xFF6366F1)), label: 'Home'),
          NavigationDestination(icon: Icon(Icons.video_library_outlined), selectedIcon: Icon(Icons.video_library, color: Color(0xFF6366F1)), label: 'Courses'),
        ],
      ),
      floatingActionButton: _currentIndex == 1
          ? FloatingActionButton.extended(
        backgroundColor: const Color(0xFF6366F1),
        foregroundColor: Colors.white,
        onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const CreateCoursePage())),
        icon: const Icon(Icons.add),
        label: Text(lang.t('create_course'), style: const TextStyle(fontWeight: FontWeight.bold)),
      )
          : null,
    );
  }

  Widget _buildDashboard(LanguageProvider lang) {
    return SafeArea(
      child: RefreshIndicator(
        onRefresh: _refreshAll,
        color: const Color(0xFF6366F1),
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.all(24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // ── Header ──
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(lang.t('welcome'), style: TextStyle(color: Colors.grey[600], fontSize: 16)),
                      const SizedBox(height: 4),
                      Text(_profile?.fName ?? 'Teacher', style: const TextStyle(fontSize: 28, fontWeight: FontWeight.bold, color: Color(0xFF1E293B))),
                      Text('ID: ${_profile?.mId ?? 'N/A'}', style: TextStyle(fontSize: 12, color: Colors.grey[500])),
                    ],
                  ),
                  InkWell(
                    onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const ProfilePage())),
                    borderRadius: BorderRadius.circular(50),
                    child: Container(
                      padding: const EdgeInsets.all(3),
                      decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: const Color(0xFF6366F1), width: 2)),
                      child: CircleAvatar(
                        radius: 26,
                        backgroundColor: Colors.white,
                        child: Text(_profile?.fName[0] ?? 'T', style: const TextStyle(color: Color(0xFF6366F1), fontSize: 22, fontWeight: FontWeight.bold)),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 40),

              // ── Live Card (original big style) ──
              _buildLiveCard(),
              const SizedBox(height: 40),

              const Text("Workspace", style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: Color(0xFF1E293B))),
              const SizedBox(height: 16),

              Row(
                children: [
                  _buildShortcutCard(
                    title: "My Courses",
                    subtitle: "Manage content & tasks",
                    icon: Icons.video_library_rounded,
                    color: Colors.indigo,
                    onTap: () => setState(() => _currentIndex = 1),
                  ),
                  const SizedBox(width: 16),
                  _buildShortcutCard(
                    title: "Profile",
                    subtitle: "Edit account settings",
                    icon: Icons.person_rounded,
                    color: Colors.blueGrey,
                    onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const ProfilePage())),
                  ),
                ],
              ),
              const SizedBox(height: 16),

              _buildIncomeCard(),
              const SizedBox(height: 28),

              // ── Latest News ──
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text("Latest News",
                      style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: Color(0xFF1E293B))),
                  if (!_isLoadingNews)
                    GestureDetector(
                      onTap: _loadAnnouncements,
                      child: Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          shape: BoxShape.circle,
                          boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.05), blurRadius: 6, offset: const Offset(0, 2))],
                        ),
                        child: const Icon(Icons.refresh_rounded, color: Color(0xFF6366F1), size: 20),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 12),
              _buildAnnouncementSection(),
              const SizedBox(height: 20),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildAnnouncementSection() {
    if (_isLoadingNews) {
      return const Center(child: Padding(padding: EdgeInsets.all(20), child: CircularProgressIndicator(color: Color(0xFF6366F1))));
    }
    if (_announcements.isEmpty) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.all(24),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(20),
          boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.04), blurRadius: 8, offset: const Offset(0, 3))],
        ),
        child: Column(children: [
          Icon(Icons.inbox_outlined, color: Colors.grey[300], size: 36),
          const SizedBox(height: 8),
          Text('No announcements yet', style: TextStyle(color: Colors.grey[400], fontSize: 14)),
        ]),
      );
    }
    return Column(
      children: _announcements.take(5).map((ann) =>
          Padding(padding: const EdgeInsets.only(bottom: 12), child: _AnnouncementCard(announcement: ann))
      ).toList(),
    );
  }

  // ── Income Card (clean white style) ──
  Widget _buildIncomeCard() {
    return GestureDetector(
      onTap: () {
        if (_profile == null) return;
        Navigator.push(context, MaterialPageRoute(
          builder: (_) => TeacherIncomePage(mId: _profile!.mId, teacherName: _profile!.fName),
        ));
      },
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(20),
          boxShadow: [BoxShadow(color: const Color(0xFFF59E0B).withOpacity(0.08), blurRadius: 15, offset: const Offset(0, 8))],
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(color: const Color(0xFFF59E0B).withOpacity(0.1), shape: BoxShape.circle),
              child: const Icon(Icons.monetization_on_rounded, color: Color(0xFFF59E0B), size: 28),
            ),
            const SizedBox(width: 16),
            const Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Income', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Color(0xFF1E293B))),
                  SizedBox(height: 4),
                  Text('View earnings & transactions', style: TextStyle(color: Colors.grey, fontSize: 12)),
                ],
              ),
            ),
            Icon(Icons.arrow_forward_ios, color: Colors.grey[400], size: 16),
          ],
        ),
      ),
    );
  }

  // ── Live Card (original big vertical style) ──
  Widget _buildLiveCard() {
    final bool isLoading = _isLoadingChannel || _isCreatingChannel || _isVerifying;
    return GestureDetector(
      onTap: isLoading ? null : _launchLive,
      onLongPress: _channel != null ? _forceRecreateChannel : null,
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 32),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: _channel != null
                ? [const Color(0xFF4CAF50), const Color(0xFF66BB6A)]
                : [const Color(0xFFFF416C), const Color(0xFFFF4B2B)],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          borderRadius: BorderRadius.circular(24),
          boxShadow: [
            BoxShadow(
              color: (_channel != null ? const Color(0xFF4CAF50) : const Color(0xFFFF416C)).withOpacity(0.4),
              blurRadius: 20,
              offset: const Offset(0, 10),
            )
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(color: Colors.white.withOpacity(0.2), shape: BoxShape.circle),
                  child: isLoading
                      ? const SizedBox(width: 36, height: 36, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 3))
                      : const Icon(Icons.podcasts, color: Colors.white, size: 36),
                ),
                _buildStatusBadge(),
              ],
            ),
            const SizedBox(height: 24),
            Text(_getCardTitle(), style: const TextStyle(color: Colors.white, fontSize: 26, fontWeight: FontWeight.bold)),
            const SizedBox(height: 8),
            Text(_getCardSubtitle(), style: TextStyle(color: Colors.white.withOpacity(0.9), fontSize: 15, height: 1.4)),
            if (_channelError != null) ...[
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(color: Colors.red.withOpacity(0.3), borderRadius: BorderRadius.circular(8)),
                child: Row(
                  children: [
                    const Icon(Icons.error_outline, color: Colors.white, size: 16),
                    const SizedBox(width: 8),
                    Expanded(child: Text(_channelError!, style: const TextStyle(color: Colors.white, fontSize: 12))),
                    TextButton(
                      onPressed: _createOrGetChannel,
                      style: TextButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: 8), minimumSize: Size.zero, tapTargetSize: MaterialTapTargetSize.shrinkWrap),
                      child: const Text('Retry', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildStatusBadge() {
    if (_isLoadingChannel) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(color: Colors.white.withOpacity(0.3), borderRadius: BorderRadius.circular(20)),
        child: const Row(children: [
          SizedBox(width: 12, height: 12, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2)),
          SizedBox(width: 6),
          Text("Loading...", style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
        ]),
      );
    }
    if (_isCreatingChannel) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(color: Colors.orange, borderRadius: BorderRadius.circular(20)),
        child: const Row(children: [
          SizedBox(width: 12, height: 12, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2)),
          SizedBox(width: 6),
          Text("Creating...", style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
        ]),
      );
    }
    if (_isVerifying) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(color: Colors.blue, borderRadius: BorderRadius.circular(20)),
        child: const Row(children: [
          SizedBox(width: 12, height: 12, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2)),
          SizedBox(width: 6),
          Text("Verifying...", style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
        ]),
      );
    }
    if (_channel != null) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(20)),
        child: const Row(children: [
          Icon(Icons.check_circle, color: Color(0xFF4CAF50), size: 16),
          SizedBox(width: 6),
          Text("READY", style: TextStyle(color: Color(0xFF4CAF50), fontWeight: FontWeight.bold)),
        ]),
      );
    }
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(20)),
      child: const Row(children: [
        Icon(Icons.add_circle_outline, color: Color(0xFFFF416C), size: 16),
        SizedBox(width: 6),
        Text("NEW", style: TextStyle(color: Color(0xFFFF416C), fontWeight: FontWeight.bold)),
      ]),
    );
  }

  String _getCardTitle() {
    if (_isLoadingChannel) return "Loading...";
    if (_isCreatingChannel) return "Creating Channel...";
    if (_isVerifying) return "Verifying Channel...";
    if (_channel != null) return "Start Broadcasting";
    return "Create Live Channel";
  }

  String _getCardSubtitle() {
    if (_isLoadingChannel) return "Checking your channel status...";
    if (_isCreatingChannel) return "Setting up your personal live channel...";
    if (_isVerifying) return "Verifying channel with AWS...";
    if (_channel != null) return "Your channel is ready! Tap to start streaming.";
    return "First time? Tap to create your personal live channel.";
  }

  Widget _buildShortcutCard({
    required String title,
    required String subtitle,
    required IconData icon,
    required Color color,
    required VoidCallback onTap,
  }) {
    return Expanded(
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(20),
            boxShadow: [BoxShadow(color: color.withOpacity(0.08), blurRadius: 15, offset: const Offset(0, 8))],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(color: color.withOpacity(0.1), shape: BoxShape.circle),
                child: Icon(icon, color: color, size: 28),
              ),
              const SizedBox(height: 16),
              FittedBox(fit: BoxFit.scaleDown, child: Text(title, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: Color(0xFF1E293B)))),
              const SizedBox(height: 4),
              FittedBox(fit: BoxFit.scaleDown, child: Text(subtitle, style: TextStyle(color: Colors.grey[500], fontSize: 12))),
            ],
          ),
        ),
      ),
    );
  }
}

// ── Announcement Card (clean white style) ──
class _AnnouncementCard extends StatefulWidget {
  final Map announcement;
  const _AnnouncementCard({required this.announcement});
  @override
  State<_AnnouncementCard> createState() => _AnnouncementCardState();
}

class _AnnouncementCardState extends State<_AnnouncementCard> {
  bool _expanded = false;

  static const Map<String, Map<String, dynamic>> _categoryStyle = {
    'general':     {'label': 'General',     'icon': Icons.campaign_outlined,     'color': Color(0xFF6366F1)},
    'update':      {'label': 'Update',      'icon': Icons.system_update_rounded, 'color': Color(0xFF22C55E)},
    'maintenance': {'label': 'Maintenance', 'icon': Icons.build_outlined,        'color': Color(0xFFF59E0B)},
    'feature':     {'label': 'Feature',     'icon': Icons.auto_awesome_outlined, 'color': Color(0xFF8B5CF6)},
    'live':        {'label': 'Live',        'icon': Icons.podcasts_rounded,      'color': Color(0xFFEF4444)},
    'roadmap':     {'label': 'Roadmap',     'icon': Icons.map_outlined,          'color': Color(0xFF0EA5E9)},
  };

  String _formatDate(String? raw) {
    if (raw == null) return '';
    try {
      final dt = DateTime.parse(raw).toLocal();
      return '${dt.year}/${dt.month.toString().padLeft(2, '0')}/${dt.day.toString().padLeft(2, '0')} '
          '${dt.hour.toString().padLeft(2, '0')}:${dt.minute.toString().padLeft(2, '0')}';
    } catch (_) { return raw; }
  }

  @override
  Widget build(BuildContext context) {
    final ann      = widget.announcement;
    final category = ann['category'] ?? 'general';
    final style    = _categoryStyle[category] ?? _categoryStyle['general']!;
    final color    = style['color'] as Color;
    final icon     = style['icon'] as IconData;

    return GestureDetector(
      onTap: () => setState(() => _expanded = !_expanded),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        width: double.infinity,
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(20),
          boxShadow: [BoxShadow(color: color.withOpacity(0.06), blurRadius: 12, offset: const Offset(0, 4))],
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(color: color.withOpacity(0.1), shape: BoxShape.circle),
              child: Icon(icon, color: color, size: 16),
            ),
            const SizedBox(width: 10),
            Text(style['label'] as String,
                style: TextStyle(color: color, fontSize: 12, fontWeight: FontWeight.w600)),
            const Spacer(),
            Text(_formatDate(ann['createdAt']), style: TextStyle(color: Colors.grey[400], fontSize: 11)),
            const SizedBox(width: 6),
            AnimatedRotation(
              turns: _expanded ? 0.5 : 0,
              duration: const Duration(milliseconds: 200),
              child: Icon(Icons.keyboard_arrow_down, color: Colors.grey[400], size: 18),
            ),
          ]),
          const SizedBox(height: 12),
          Text(ann['title'] ?? '',
              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15, color: Color(0xFF1E293B))),
          AnimatedCrossFade(
            firstChild: Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(ann['content'] ?? '', maxLines: 2, overflow: TextOverflow.ellipsis,
                  style: TextStyle(color: Colors.grey[600], fontSize: 13, height: 1.4)),
            ),
            secondChild: Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(ann['content'] ?? '',
                  style: TextStyle(color: Colors.grey[600], fontSize: 13, height: 1.5)),
            ),
            crossFadeState: _expanded ? CrossFadeState.showSecond : CrossFadeState.showFirst,
            duration: const Duration(milliseconds: 200),
          ),
        ]),
      ),
    );
  }
}