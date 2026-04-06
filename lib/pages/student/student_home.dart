// Path: lib/pages/student/student_home.dart
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:provider/provider.dart';
import '../../config/database.dart';
import '../../providers/language_provider.dart';
import '../../providers/user_provider.dart';
import '../common/profile_page.dart';
import 'course_browser.dart';
import 'my_courses.dart';
import 'top_up_page.dart';
import 'channel_list_page.dart';

class StudentHomePage extends StatefulWidget {
  const StudentHomePage({super.key});
  @override
  State<StudentHomePage> createState() => _StudentHomePageState();
}

class _StudentHomePageState extends State<StudentHomePage> {
  int _currentIndex = 0;
  List _announcements = [];
  bool _isLoadingNews = true;

  static const String _annUrl =
      '${DatabaseConfig.baseUrl}${DatabaseConfig.projectPath}/api/get_announcements.php';

  final List<Widget> _pages = [
    const SizedBox.shrink(),
    const CourseBrowserPage(),
    const MyCoursesPage(),
  ];

  @override
  void initState() {
    super.initState();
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

  @override
  Widget build(BuildContext context) {
    final userProvider = Provider.of<UserProvider>(context);
    final lang = Provider.of<LanguageProvider>(context);
    final Widget bodyContent = _currentIndex == 0
        ? _buildDashboard(lang, userProvider)
        : _pages[_currentIndex];

    return Scaffold(
      body: bodyContent,
      bottomNavigationBar: NavigationBar(
        selectedIndex: _currentIndex,
        onDestinationSelected: (i) => setState(() => _currentIndex = i),
        backgroundColor: Colors.white,
        elevation: 10,
        indicatorColor: const Color(0xFF6366F1).withOpacity(0.2),
        destinations: const [
          NavigationDestination(icon: Icon(Icons.home_rounded), label: 'Home'),
          NavigationDestination(icon: Icon(Icons.search_rounded), label: 'Browse'),
          NavigationDestination(icon: Icon(Icons.school_rounded), label: 'My Courses'),
        ],
      ),
    );
  }

  Widget _buildDashboard(LanguageProvider lang, UserProvider user) {
    return SafeArea(
      child: RefreshIndicator(
        onRefresh: () async {
          await user.refreshBalance();
          await _loadAnnouncements();
        },
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.all(24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Header
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Flexible(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text("Hello, ${user.fName} 👋",
                          style: const TextStyle(fontSize: 26, fontWeight: FontWeight.bold, color: Color(0xFF1E293B))),
                      Text(lang.t('welcome'), style: TextStyle(color: Colors.grey[600], fontSize: 16)),
                    ]),
                  ),
                  const SizedBox(width: 16),
                  GestureDetector(
                    onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const ProfilePage())),
                    child: Container(
                      padding: const EdgeInsets.all(2),
                      decoration: BoxDecoration(shape: BoxShape.circle,
                          border: Border.all(color: const Color(0xFF6366F1), width: 2)),
                      child: CircleAvatar(
                        radius: 24, backgroundColor: Colors.white,
                        child: Text(user.fName.isNotEmpty ? user.fName[0] : 'U',
                            style: const TextStyle(color: Color(0xFF6366F1), fontWeight: FontWeight.bold)),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 30),

              // ACoin card (kept as-is)
              GestureDetector(
                onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const TopUpPage())),
                child: Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(24),
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(colors: [Color(0xFF6366F1), Color(0xFF4338CA)],
                        begin: Alignment.topLeft, end: Alignment.bottomRight),
                    borderRadius: BorderRadius.circular(24),
                    boxShadow: [BoxShadow(color: const Color(0xFF6366F1).withOpacity(0.4), blurRadius: 20, offset: const Offset(0, 10))],
                  ),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                      const Icon(Icons.account_balance_wallet, color: Colors.white70),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                        decoration: BoxDecoration(color: Colors.white.withOpacity(0.2), borderRadius: BorderRadius.circular(20)),
                        child: const Text("Tap to Top Up", style: TextStyle(color: Colors.white, fontSize: 12)),
                      ),
                    ]),
                    const SizedBox(height: 20),
                    Text(user.balance.toStringAsFixed(0),
                        style: const TextStyle(color: Colors.white, fontSize: 40, fontWeight: FontWeight.bold)),
                    const Text("Available ACoin", style: TextStyle(color: Colors.white70)),
                    const SizedBox(height: 20),
                    Text(user.mId, style: const TextStyle(color: Colors.white54, letterSpacing: 2, fontFamily: 'Monospace')),
                  ]),
                ),
              ),
              const SizedBox(height: 30),

              // Explore
              const Text("Explore", style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: Color(0xFF1E293B))),
              const SizedBox(height: 16),
              Row(children: [
                _buildQuickAction(Icons.search, "Browse", Colors.orange, () => setState(() => _currentIndex = 1)),
                const SizedBox(width: 16),
                _buildQuickAction(Icons.play_circle_outline, "Learning", Colors.blue, () => setState(() => _currentIndex = 2)),
              ]),

              // Live (clean white style)
              const SizedBox(height: 28),
              const Text("Live", style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: Color(0xFF1E293B))),
              const SizedBox(height: 12),
              GestureDetector(
                onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const ChannelListPage())),
                child: Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(20),
                    boxShadow: [BoxShadow(color: const Color(0xFF7C3AED).withOpacity(0.08), blurRadius: 15, offset: const Offset(0, 8))],
                  ),
                  child: Row(children: [
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(color: const Color(0xFF7C3AED).withOpacity(0.1), shape: BoxShape.circle),
                      child: const Icon(Icons.live_tv_rounded, color: Color(0xFF7C3AED), size: 28),
                    ),
                    const SizedBox(width: 16),
                    const Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text("Watch Live", style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Color(0xFF1E293B))),
                      SizedBox(height: 4),
                      Text("Join a live class now", style: TextStyle(color: Colors.grey, fontSize: 12)),
                    ])),
                    Icon(Icons.arrow_forward_ios, color: Colors.grey[400], size: 16),
                  ]),
                ),
              ),

              // Latest News
              const SizedBox(height: 28),
              Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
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
              ]),
              const SizedBox(height: 12),
              _buildAnnouncementSection(),
              const SizedBox(height: 16),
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

  Widget _buildQuickAction(IconData icon, String label, Color color, VoidCallback onTap) {
    return Expanded(
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: Colors.white, borderRadius: BorderRadius.circular(20),
            boxShadow: [BoxShadow(color: color.withOpacity(0.08), blurRadius: 15, offset: const Offset(0, 8))],
          ),
          child: Column(children: [
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(color: color.withOpacity(0.1), shape: BoxShape.circle),
              child: Icon(icon, color: color, size: 24),
            ),
            const SizedBox(height: 12),
            Text(label, style: const TextStyle(fontWeight: FontWeight.bold, color: Color(0xFF1E293B))),
          ]),
        ),
      ),
    );
  }
}

// ── Announcement Card (same style as teacher_home) ──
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