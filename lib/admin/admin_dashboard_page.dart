// 路徑: lib/admin/admin_dashboard_page.dart
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:http/http.dart' as http;
import '../services/api_service.dart';
import '../pages/auth/login_page.dart';
import '../services/local_storage.dart';
import '../config/database.dart';

class AdminDashboardPage extends StatefulWidget {
  const AdminDashboardPage({super.key});
  @override
  State<AdminDashboardPage> createState() => _AdminDashboardPageState();
}

class _AdminDashboardPageState extends State<AdminDashboardPage>
    with SingleTickerProviderStateMixin {
  List _users = [];
  bool _isLoading = true;
  String _searchQuery = '';
  String _selectedMType = 'ALL';
  late TabController _tabController;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
    _loadUsers();
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  Future<void> _loadUsers() async {
    setState(() => _isLoading = true);
    final users = await ApiService.getAllUsersForAdmin();
    if (mounted) setState(() { _users = users; _isLoading = false; });
  }

  Future<void> _logout() async {
    await LocalStorage.logout();
    if (mounted) {
      Navigator.pushAndRemoveUntil(context,
          MaterialPageRoute(builder: (context) => const LoginPage()), (route) => false);
    }
  }

  void _showEditDialog(Map<String, dynamic> user) {
    final fNameCtrl   = TextEditingController(text: user['fName']);
    final nNameCtrl   = TextEditingController(text: user['nName']);
    final emailCtrl   = TextEditingController(text: user['email']);
    final telCtrl     = TextEditingController(text: user['tel'].toString());
    final addressCtrl = TextEditingController(text: user['address']);
    String mType      = user['mType'] ?? 'STUDENT';

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: Text('編輯帳戶: ${user['mId']}'),
          content: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, children: [
            TextField(controller: fNameCtrl, decoration: const InputDecoration(labelText: '全名 (fName)')),
            TextField(controller: nNameCtrl, decoration: const InputDecoration(labelText: '暱稱 (nName)')),
            TextField(controller: emailCtrl, decoration: const InputDecoration(labelText: '電郵 (Email)')),
            TextField(controller: telCtrl, decoration: const InputDecoration(labelText: '電話 (Tel)'), keyboardType: TextInputType.phone),
            TextField(controller: addressCtrl, decoration: const InputDecoration(labelText: '地址 (Address)')),
            const SizedBox(height: 10),
            DropdownButtonFormField<String>(
              initialValue: mType,
              decoration: const InputDecoration(labelText: '身份 (mType)'),
              items: const [
                DropdownMenuItem(value: 'STUDENT', child: Text('學生 (STUDENT)')),
                DropdownMenuItem(value: 'TEACHER', child: Text('老師 (TEACHER)')),
                DropdownMenuItem(value: 'ADMIN', child: Text('管理員 (ADMIN)')),
              ],
              onChanged: (val) { if (val != null) setDialogState(() => mType = val); },
            ),
          ])),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context), child: const Text('取消')),
            ElevatedButton(
              onPressed: () async {
                Navigator.pop(context);
                setState(() => _isLoading = true);
                bool success = await ApiService.updateUserByAdmin({
                  'mId': user['mId'], 'fName': fNameCtrl.text, 'nName': nNameCtrl.text,
                  'email': emailCtrl.text, 'tel': telCtrl.text, 'address': addressCtrl.text, 'mType': mType,
                });
                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                    content: Text(success ? "更新成功！" : "更新失敗！"),
                    backgroundColor: success ? Colors.green : Colors.red,
                  ));
                  _loadUsers();
                }
              },
              child: const Text('儲存修改'),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF4F7FE),
      appBar: AppBar(
        title: const Text('管理員後台'),
        backgroundColor: Colors.deepPurple,
        foregroundColor: Colors.white,
        actions: [
          IconButton(icon: const Icon(Icons.refresh), tooltip: '重新整理', onPressed: _loadUsers),
          IconButton(icon: const Icon(Icons.logout), tooltip: '登出', onPressed: _logout),
        ],
        bottom: TabBar(
          controller: _tabController,
          indicatorColor: Colors.white,
          labelColor: Colors.white,
          unselectedLabelColor: Colors.white60,
          tabs: const [
            Tab(icon: Icon(Icons.people),   text: '帳戶管理'),
            Tab(icon: Icon(Icons.flag),     text: '檢舉管理'),
            Tab(icon: Icon(Icons.campaign), text: '最新消息'),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tabController,
        children: [
          _buildUserManagement(),
          const ReportsManagementTab(),
          const AnnouncementManagementTab(),
        ],
      ),
    );
  }

  Widget _buildUserManagement() {
    if (_isLoading) return const Center(child: CircularProgressIndicator());
    final query = _searchQuery.toLowerCase();
    final filtered = _users.where((user) {
      final matchSearch = query.isEmpty ||
          (user['mId'] ?? '').toLowerCase().contains(query) ||
          (user['fName'] ?? '').toLowerCase().contains(query) ||
          (user['nName'] ?? '').toLowerCase().contains(query);
      final matchType = _selectedMType == 'ALL' || (user['mType'] ?? '') == _selectedMType;
      return matchSearch && matchType;
    }).toList();

    return Column(children: [
      Container(
        color: Colors.white,
        padding: const EdgeInsets.fromLTRB(12, 10, 12, 0),
        child: TextField(
          onChanged: (val) => setState(() => _searchQuery = val),
          decoration: InputDecoration(
            hintText: '搜尋 mId / 全名 / 暱稱...',
            prefixIcon: const Icon(Icons.search, color: Colors.deepPurple),
            suffixIcon: _searchQuery.isNotEmpty
                ? IconButton(icon: const Icon(Icons.clear, size: 18), onPressed: () => setState(() => _searchQuery = ''))
                : null,
            filled: true, fillColor: Colors.grey[100],
            contentPadding: const EdgeInsets.symmetric(vertical: 0, horizontal: 16),
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
          ),
        ),
      ),
      Container(
        color: Colors.white,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        child: SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(children: [
            const Text('身份：', style: TextStyle(fontWeight: FontWeight.bold, color: Colors.black54)),
            const SizedBox(width: 6),
            for (final item in [
              ('ALL', '全部', Colors.deepPurple, Icons.people),
              ('STUDENT', '學生', Colors.blueAccent, Icons.person),
              ('TEACHER', '老師', Colors.redAccent, Icons.school),
              ('ADMIN', '管理員', Colors.purple, Icons.security),
            ])
              Padding(
                padding: const EdgeInsets.only(right: 8),
                child: FilterChip(
                  avatar: Icon(item.$4, size: 14, color: _selectedMType == item.$1 ? item.$3 : Colors.grey[500]),
                  label: Text(item.$2),
                  selected: _selectedMType == item.$1,
                  selectedColor: item.$3.withOpacity(0.15),
                  checkmarkColor: item.$3,
                  labelStyle: TextStyle(
                    color: _selectedMType == item.$1 ? item.$3 : Colors.black54,
                    fontWeight: _selectedMType == item.$1 ? FontWeight.bold : FontWeight.normal,
                    fontSize: 12,
                  ),
                  onSelected: (_) => setState(() => _selectedMType = item.$1),
                ),
              ),
          ]),
        ),
      ),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
        child: Align(alignment: Alignment.centerLeft,
            child: Text('共 ${filtered.length} 個帳戶', style: TextStyle(color: Colors.grey[500], fontSize: 12))),
      ),
      Expanded(
        child: filtered.isEmpty
            ? Center(child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                Icon(Icons.search_off, color: Colors.grey[300], size: 56),
                const SizedBox(height: 12),
                Text('沒有符合的帳戶', style: TextStyle(color: Colors.grey[500], fontSize: 16)),
              ]))
            : ListView.builder(
                padding: const EdgeInsets.all(8),
                itemCount: filtered.length,
                itemBuilder: (ctx, i) {
                  final user = filtered[i];
                  return Card(
                    elevation: 2,
                    margin: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    child: ExpansionTile(
                      leading: CircleAvatar(
                        backgroundColor: user['mType'] == 'ADMIN' ? Colors.purple
                            : (user['mType'] == 'TEACHER' ? Colors.redAccent : Colors.blueAccent),
                        child: Icon(
                          user['mType'] == 'ADMIN' ? Icons.security
                              : (user['mType'] == 'TEACHER' ? Icons.school : Icons.person),
                          color: Colors.white,
                        ),
                      ),
                      title: Text("${user['fName']} (${user['mId']})", style: const TextStyle(fontWeight: FontWeight.bold)),
                      subtitle: Text("${user['mType']} | 📞 ${user['tel']}"),
                      children: [
                        Padding(
                          padding: const EdgeInsets.all(16.0),
                          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            Text("📧 電郵: ${user['email']}"),
                            Text("🏠 地址: ${user['address']}"),
                            const Divider(height: 24),
                            const Text("📚 已報名課程:", style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                            const SizedBox(height: 8),
                            Container(
                              width: double.infinity, padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(color: Colors.grey[100], borderRadius: BorderRadius.circular(8)),
                              child: Text(user['enrolled_courses'] ?? '無報名紀錄',
                                  style: const TextStyle(color: Colors.black87, height: 1.5)),
                            ),
                            const SizedBox(height: 16),
                            SizedBox(width: double.infinity,
                              child: ElevatedButton.icon(
                                icon: const Icon(Icons.edit),
                                label: const Text("編輯帳戶資料"),
                                style: ElevatedButton.styleFrom(
                                    backgroundColor: Colors.amber[700], foregroundColor: Colors.white,
                                    padding: const EdgeInsets.symmetric(vertical: 12)),
                                onPressed: () => _showEditDialog(user),
                              ),
                            ),
                          ]),
                        ),
                      ],
                    ),
                  );
                },
              ),
      ),
    ]);
  }
}

// ══════════════════════════════════════════════════
//  檢舉管理 Tab
// ══════════════════════════════════════════════════
class ReportsManagementTab extends StatefulWidget {
  const ReportsManagementTab({super.key});
  @override
  State<ReportsManagementTab> createState() => _ReportsManagementTabState();
}

class _ReportsManagementTabState extends State<ReportsManagementTab> {
  String _filter = 'pending';
  static const List<Map<String, dynamic>> _banDurations = [
    {'label': '3 天', 'days': 3, 'icon': Icons.looks_3},
    {'label': '1 星期', 'days': 7, 'icon': Icons.view_week},
    {'label': '1 個月', 'days': 30, 'icon': Icons.calendar_month},
    {'label': '1 年', 'days': 365, 'icon': Icons.calendar_today},
    {'label': '永久', 'days': null, 'icon': Icons.block},
  ];

  Future<void> _showBanDialog(String reportId, String reportedUserId, String reportedDisplayName, String reportedText) async {
    int? selectedDays = 7;
    await showDialog(context: context, builder: (ctx) => StatefulBuilder(builder: (context, setDialogState) => AlertDialog(
      title: const Row(children: [Icon(Icons.gavel, color: Colors.red), SizedBox(width: 8), Text('選擇禁言時長')]),
      content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
        Container(padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(color: Colors.red.withOpacity(0.05), borderRadius: BorderRadius.circular(8), border: Border.all(color: Colors.red.withOpacity(0.2))),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [const Icon(Icons.person, size: 14, color: Colors.red), const SizedBox(width: 6),
              Text(reportedDisplayName, style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.red))]),
            const SizedBox(height: 2),
            Text('帳號 ID: $reportedUserId', style: TextStyle(color: Colors.grey[600], fontSize: 11)),
          ])),
        const SizedBox(height: 10),
        Container(padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(color: Colors.grey[100], borderRadius: BorderRadius.circular(8)),
          child: Text('"$reportedText"', style: const TextStyle(color: Colors.black54, fontSize: 13, fontStyle: FontStyle.italic))),
        const SizedBox(height: 16),
        const Text('禁言時長：', style: TextStyle(fontWeight: FontWeight.bold)),
        const SizedBox(height: 10),
        Wrap(spacing: 8, runSpacing: 8, children: _banDurations.map((d) {
          final isSelected = selectedDays == d['days'];
          final isPermanent = d['days'] == null;
          return GestureDetector(
            onTap: () => setDialogState(() => selectedDays = d['days']),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 150),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: BoxDecoration(
                color: isSelected ? (isPermanent ? Colors.red : Colors.deepPurple) : Colors.grey[100],
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: isSelected ? (isPermanent ? Colors.red : Colors.deepPurple) : Colors.grey[300]!, width: 1.5),
              ),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                Icon(d['icon'] as IconData, size: 16, color: isSelected ? Colors.white : (isPermanent ? Colors.red : Colors.grey[600])),
                const SizedBox(width: 6),
                Text(d['label'] as String, style: TextStyle(
                  color: isSelected ? Colors.white : (isPermanent ? Colors.red : Colors.black87),
                  fontWeight: isSelected ? FontWeight.bold : FontWeight.normal, fontSize: 13)),
              ]),
            ),
          );
        }).toList()),
        if (selectedDays == null) ...[
          const SizedBox(height: 12),
          Container(padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(color: Colors.red.withOpacity(0.08), borderRadius: BorderRadius.circular(8)),
            child: const Row(children: [Icon(Icons.warning_amber, color: Colors.red, size: 16), SizedBox(width: 6),
              Text('永久禁言無法撤回，請謹慎操作', style: TextStyle(color: Colors.red, fontSize: 12))])),
        ],
      ]),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('取消')),
        ElevatedButton.icon(
          icon: const Icon(Icons.gavel, size: 16),
          label: Text(selectedDays == null ? '確認永久禁言' : '確認禁言'),
          style: ElevatedButton.styleFrom(backgroundColor: selectedDays == null ? Colors.red : Colors.deepPurple, foregroundColor: Colors.white),
          onPressed: () async { Navigator.pop(ctx); await _executeBan(reportId, reportedUserId, reportedDisplayName, reportedText, selectedDays); },
        ),
      ],
    )));
  }

  Future<void> _executeBan(String reportId, String userId, String displayName, String reason, int? days) async {
    DateTime? bannedUntil;
    if (days != null) bannedUntil = DateTime.now().add(Duration(days: days));
    final batch = FirebaseFirestore.instance.batch();
    batch.set(FirebaseFirestore.instance.collection('banned_users').doc(userId), {
      'userId': userId, 'displayName': displayName, 'bannedAt': FieldValue.serverTimestamp(),
      'bannedBy': 'admin', 'reason': reason,
      'bannedUntil': bannedUntil != null ? Timestamp.fromDate(bannedUntil) : null, 'durationDays': days,
    });
    batch.update(FirebaseFirestore.instance.collection('reports').doc(reportId), {
      'status': 'banned', 'processedAt': FieldValue.serverTimestamp(), 'processedBy': 'admin', 'banDurationDays': days,
    });
    await batch.commit();
    final pendingReports = await FirebaseFirestore.instance.collection('reports').where('reportedUserId', isEqualTo: userId).get();
    for (final doc in pendingReports.docs) {
      if ((doc.data()['status'] ?? '') == 'pending') {
        await doc.reference.update({'status': 'banned', 'processedAt': FieldValue.serverTimestamp(), 'processedBy': 'admin'});
      }
    }
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text('⛔ $displayName ($userId) 已被全域禁言 ${days == null ? "永久" : "$days 天"}'),
        backgroundColor: Colors.red, duration: const Duration(seconds: 3),
      ));
    }
  }

  Future<void> _dismissReport(String reportId) async {
    final reportDoc = await FirebaseFirestore.instance.collection('reports').doc(reportId).get();
    final data = reportDoc.data() ?? {};
    final reportedUserId = data['reportedUserId'] ?? data['reportedUser'] ?? '';
    final chatCollection = data['chatCollection'] ?? '';
    final batch = FirebaseFirestore.instance.batch();
    batch.update(FirebaseFirestore.instance.collection('reports').doc(reportId),
        {'status': 'dismissed', 'processedAt': FieldValue.serverTimestamp(), 'processedBy': 'admin'});
    if (reportedUserId.isNotEmpty && chatCollection.isNotEmpty) {
      batch.delete(FirebaseFirestore.instance.collection('chat_bans').doc('${chatCollection}_$reportedUserId'));
    }
    await batch.commit();
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        content: Text('✅ 已駁回此檢舉，禁言已解除'), backgroundColor: Colors.grey, duration: Duration(seconds: 2)));
    }
  }

  Future<void> _unbanUser(String reportId, String userId, String displayName) async {
    final confirm = await showDialog<bool>(context: context, builder: (ctx) => AlertDialog(
      title: const Text('解除禁言'),
      content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Text('確定要解除以下帳號的全域禁言嗎？'), const SizedBox(height: 8),
        Text(displayName, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
        Text('帳號 ID: $userId', style: TextStyle(color: Colors.grey[600], fontSize: 12)),
      ]),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('取消')),
        ElevatedButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('確認解除')),
      ],
    ));
    if (confirm != true) return;
    final batch = FirebaseFirestore.instance.batch();
    batch.delete(FirebaseFirestore.instance.collection('banned_users').doc(userId));
    batch.update(FirebaseFirestore.instance.collection('reports').doc(reportId),
        {'status': 'dismissed', 'processedAt': FieldValue.serverTimestamp()});
    await batch.commit();
    final chatBansSnapshot = await FirebaseFirestore.instance.collection('chat_bans').get();
    for (final doc in chatBansSnapshot.docs) {
      if ((doc.data()['userId'] ?? '') == userId) await doc.reference.delete();
    }
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text('✅ 已解除 $displayName 的禁言'), backgroundColor: Colors.green));
    }
  }

  Color  _statusColor(String s) => s == 'pending' ? Colors.orange : s == 'banned' ? Colors.red : Colors.grey;
  String _statusLabel(String s) => s == 'pending' ? '待審核' : s == 'banned' ? '已禁言' : '已駁回';

  @override
  Widget build(BuildContext context) {
    return Column(children: [
      Container(
        color: Colors.white,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        child: Row(children: [
          const Text('篩選：', style: TextStyle(fontWeight: FontWeight.bold, color: Colors.black54)),
          const SizedBox(width: 8),
          Expanded(child: SingleChildScrollView(scrollDirection: Axis.horizontal, child: Row(children: [
            for (final f in [('all','全部',Colors.deepPurple),('pending','待審核',Colors.orange),('banned','已禁言',Colors.red),('dismissed','已駁回',Colors.grey)])
              Padding(padding: const EdgeInsets.only(right: 8), child: FilterChip(
                label: Text(f.$2), selected: _filter == f.$1,
                selectedColor: f.$3.withOpacity(0.2), checkmarkColor: f.$3,
                labelStyle: TextStyle(color: _filter == f.$1 ? f.$3 : Colors.black54,
                    fontWeight: _filter == f.$1 ? FontWeight.bold : FontWeight.normal),
                onSelected: (_) => setState(() => _filter = f.$1),
              )),
          ]))),
        ]),
      ),
      Expanded(child: StreamBuilder<QuerySnapshot>(
        stream: FirebaseFirestore.instance.collection('reports').orderBy('timestamp', descending: true).snapshots(),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) return const Center(child: CircularProgressIndicator());
          if (snapshot.hasError) return Center(child: Text('錯誤：${snapshot.error}'));
          final allDocs = snapshot.data?.docs ?? [];
          final docs = _filter == 'all' ? allDocs : allDocs.where((doc) {
            final data = doc.data() as Map<String, dynamic>;
            return (data['status'] ?? 'pending') == _filter;
          }).toList();
          if (docs.isEmpty) {
            return Center(child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
              Icon(Icons.check_circle_outline, color: Colors.green[300], size: 56), const SizedBox(height: 16),
              Text(_filter == 'pending' ? '目前沒有待審核的檢舉 🎉' : '沒有符合的紀錄',
                  style: TextStyle(color: Colors.grey[600], fontSize: 16)),
            ]));
          }
          return ListView.builder(
            padding: const EdgeInsets.all(8), itemCount: docs.length,
            itemBuilder: (ctx, i) {
              final doc = docs[i];
              final data = doc.data() as Map<String, dynamic>;
              final status = data['status'] ?? 'pending';
              final reportedUserId        = data['reportedUserId']        ?? data['reportedUser'] ?? '';
              final reportedDisplayName   = data['reportedDisplayName']   ?? data['reportedUser'] ?? 'Unknown';
              final reportedText          = data['reportedText']          ?? '';
              final reportedByDisplayName = data['reportedByDisplayName'] ?? data['reportedBy']   ?? '';
              final channelName           = data['channelName']           ?? '';
              final teacherName           = data['teacherName']           ?? '';
              final timestamp             = data['timestamp'] as Timestamp?;
              final banDays               = data['banDurationDays'];
              return Card(
                elevation: 2, margin: const EdgeInsets.symmetric(vertical: 6, horizontal: 4),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12),
                    side: BorderSide(color: _statusColor(status).withOpacity(0.4), width: 1.5)),
                child: Padding(padding: const EdgeInsets.all(14), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Row(children: [
                    CircleAvatar(radius: 18, backgroundColor: _statusColor(status).withOpacity(0.15),
                        child: Icon(Icons.flag, color: _statusColor(status), size: 18)),
                    const SizedBox(width: 10),
                    Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(reportedDisplayName, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
                      Text('ID: $reportedUserId', style: TextStyle(color: Colors.grey[500], fontSize: 11)),
                      if (timestamp != null) Text(_formatTimestamp(timestamp), style: TextStyle(color: Colors.grey[400], fontSize: 10)),
                    ])),
                    Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                        decoration: BoxDecoration(color: _statusColor(status).withOpacity(0.1),
                            borderRadius: BorderRadius.circular(12), border: Border.all(color: _statusColor(status).withOpacity(0.5))),
                        child: Text(_statusLabel(status), style: TextStyle(color: _statusColor(status), fontWeight: FontWeight.bold, fontSize: 12)),
                      ),
                      if (status == 'banned' && banDays != null) ...[
                        const SizedBox(height: 4),
                        Text(banDays == null ? '永久' : '$banDays 天', style: TextStyle(color: Colors.grey[500], fontSize: 11)),
                      ],
                    ]),
                  ]),
                  const SizedBox(height: 10),
                  Container(width: double.infinity, padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(color: Colors.grey[50], borderRadius: BorderRadius.circular(8), border: Border.all(color: Colors.grey[200]!)),
                    child: Text('"$reportedText"', style: const TextStyle(fontSize: 13, color: Colors.black87, fontStyle: FontStyle.italic))),
                  const SizedBox(height: 8),
                  Wrap(spacing: 8, runSpacing: 4, children: [
                    _infoChip(Icons.person_outline, '檢舉人: $reportedByDisplayName', Colors.blue),
                    _infoChip(Icons.live_tv, '頻道: $channelName', Colors.purple),
                    if (teacherName.isNotEmpty) _infoChip(Icons.school, '教師: $teacherName', Colors.teal),
                  ]),
                  if (status == 'pending') ...[
                    const SizedBox(height: 12), const Divider(height: 1), const SizedBox(height: 12),
                    Row(children: [
                      Expanded(child: OutlinedButton.icon(icon: const Icon(Icons.close, size: 16), label: const Text('駁回'),
                          style: OutlinedButton.styleFrom(foregroundColor: Colors.grey[600], side: BorderSide(color: Colors.grey[400]!)),
                          onPressed: () => _dismissReport(doc.id))),
                      const SizedBox(width: 10),
                      Expanded(child: ElevatedButton.icon(icon: const Icon(Icons.gavel, size: 16), label: const Text('禁言'),
                          style: ElevatedButton.styleFrom(backgroundColor: Colors.red, foregroundColor: Colors.white),
                          onPressed: () => _showBanDialog(doc.id, reportedUserId, reportedDisplayName, reportedText))),
                    ]),
                  ],
                  if (status == 'banned') ...[
                    const SizedBox(height: 10),
                    SizedBox(width: double.infinity, child: OutlinedButton.icon(
                        icon: const Icon(Icons.lock_open, size: 16), label: const Text('解除全域禁言'),
                        style: OutlinedButton.styleFrom(foregroundColor: Colors.orange, side: const BorderSide(color: Colors.orange)),
                        onPressed: () => _unbanUser(doc.id, reportedUserId, reportedDisplayName))),
                  ],
                ])),
              );
            },
          );
        },
      )),
    ]);
  }

  Widget _infoChip(IconData icon, String label, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(color: color.withOpacity(0.08), borderRadius: BorderRadius.circular(12)),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Icon(icon, size: 11, color: color), const SizedBox(width: 4),
        Text(label, style: TextStyle(color: color, fontSize: 11, fontWeight: FontWeight.w500)),
      ]),
    );
  }

  String _formatTimestamp(Timestamp ts) {
    final dt = ts.toDate().toLocal();
    return '${dt.year}/${dt.month.toString().padLeft(2,'0')}/${dt.day.toString().padLeft(2,'0')} '
        '${dt.hour.toString().padLeft(2,'0')}:${dt.minute.toString().padLeft(2,'0')}';
  }
}

// ══════════════════════════════════════════════════
//  最新消息管理 Tab
// ══════════════════════════════════════════════════
class AnnouncementManagementTab extends StatefulWidget {
  const AnnouncementManagementTab({super.key});
  @override
  State<AnnouncementManagementTab> createState() => _AnnouncementManagementTabState();
}

class _AnnouncementManagementTabState extends State<AnnouncementManagementTab> {
  static const String _getUrl    = '${DatabaseConfig.baseUrl}${DatabaseConfig.projectPath}/api/get_announcements.php';
  static const String _createUrl = '${DatabaseConfig.baseUrl}${DatabaseConfig.projectPath}/api/create_announcement.php';
  static const String _deleteUrl = '${DatabaseConfig.baseUrl}${DatabaseConfig.projectPath}/api/delete_announcement.php';

  final _titleCtrl   = TextEditingController();
  final _contentCtrl = TextEditingController();
  String _selectedCategory = 'general';
  bool _isPosting = false;
  bool _isLoading = true;
  List _announcements = [];

  static const Map<String, Map<String, dynamic>> _categories = {
    'general':     {'label': '📢 一般消息', 'color': Color(0xFF6366F1)},
    'update':      {'label': '🔄 版本更新', 'color': Color(0xFF22C55E)},
    'maintenance': {'label': '🔧 系統維護', 'color': Color(0xFFF59E0B)},
  };

  @override
  void initState() { super.initState(); _loadAnnouncements(); }

  @override
  void dispose() { _titleCtrl.dispose(); _contentCtrl.dispose(); super.dispose(); }

  Future<void> _loadAnnouncements() async {
    setState(() => _isLoading = true);
    try {
      final resp = await http.get(Uri.parse(_getUrl));
      if (resp.statusCode == 200) {
        final data = jsonDecode(resp.body);
        if (mounted && data['success'] == true) {
          setState(() { _announcements = data['announcements'] ?? []; _isLoading = false; });
          return;
        }
      }
    } catch (_) {}
    if (mounted) setState(() => _isLoading = false);
  }

  Future<void> _postAnnouncement() async {
    final title   = _titleCtrl.text.trim();
    final content = _contentCtrl.text.trim();
    if (title.isEmpty || content.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('請填寫標題和內容'), backgroundColor: Colors.orange));
      return;
    }
    setState(() => _isPosting = true);
    try {
      final resp = await http.post(Uri.parse(_createUrl), body: {'title': title, 'content': content, 'category': _selectedCategory});
      final data = jsonDecode(resp.body);
      if (mounted) {
        if (data['success'] == true) {
          _titleCtrl.clear(); _contentCtrl.clear();
          setState(() => _selectedCategory = 'general');
          ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('✅ 消息已發布！'), backgroundColor: Colors.green));
          _loadAnnouncements();
        } else {
          ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(data['message'] ?? '發布失敗'), backgroundColor: Colors.red));
        }
      }
    } catch (_) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('網絡錯誤'), backgroundColor: Colors.red));
    }
    if (mounted) setState(() => _isPosting = false);
  }

  Future<void> _deleteAnnouncement(String annId, String title) async {
    final confirm = await showDialog<bool>(context: context, builder: (ctx) => AlertDialog(
      title: const Text('確認刪除'),
      content: Text('確定要刪除「$title」嗎？'),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('取消')),
        ElevatedButton(onPressed: () => Navigator.pop(ctx, true),
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red, foregroundColor: Colors.white),
            child: const Text('刪除')),
      ],
    ));
    if (confirm != true) return;
    try {
      final resp = await http.post(Uri.parse(_deleteUrl), body: {'annId': annId});
      final data = jsonDecode(resp.body);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(data['success'] == true ? '✅ 已刪除' : '刪除失敗'),
          backgroundColor: data['success'] == true ? Colors.green : Colors.red));
        if (data['success'] == true) _loadAnnouncements();
      }
    } catch (_) {}
  }

  String _formatDate(String? raw) {
    if (raw == null) return '';
    try {
      final dt = DateTime.parse(raw).toLocal();
      return '${dt.year}/${dt.month.toString().padLeft(2,'0')}/${dt.day.toString().padLeft(2,'0')} '
          '${dt.hour.toString().padLeft(2,'0')}:${dt.minute.toString().padLeft(2,'0')}';
    } catch (_) { return raw; }
  }

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        // 發布表單
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(14),
              boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.05), blurRadius: 8, offset: const Offset(0, 3))]),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Row(children: [Icon(Icons.add_circle, color: Colors.deepPurple, size: 20), SizedBox(width: 8),
              Text('發布新消息', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: Colors.deepPurple))]),
            const SizedBox(height: 14),
            const Text('分類', style: TextStyle(fontSize: 13, color: Colors.black54, fontWeight: FontWeight.w500)),
            const SizedBox(height: 6),
            Wrap(spacing: 8, children: _categories.entries.map((e) {
              final isSelected = _selectedCategory == e.key;
              final color = e.value['color'] as Color;
              return GestureDetector(
                onTap: () => setState(() => _selectedCategory = e.key),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 150),
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                  decoration: BoxDecoration(
                    color: isSelected ? color : Colors.grey[100],
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: isSelected ? color : Colors.grey[300]!, width: 1.5),
                  ),
                  child: Text(e.value['label'] as String, style: TextStyle(
                    color: isSelected ? Colors.white : Colors.black54,
                    fontWeight: isSelected ? FontWeight.bold : FontWeight.normal, fontSize: 13)),
                ),
              );
            }).toList()),
            const SizedBox(height: 14),
            TextField(controller: _titleCtrl, decoration: InputDecoration(labelText: '標題', hintText: '例如：系統維護通知',
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12))),
            const SizedBox(height: 12),
            TextField(controller: _contentCtrl, maxLines: 4, decoration: InputDecoration(labelText: '內容', hintText: '輸入公告內容...',
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12))),
            const SizedBox(height: 14),
            SizedBox(width: double.infinity, child: ElevatedButton.icon(
              onPressed: _isPosting ? null : _postAnnouncement,
              icon: _isPosting ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                  : const Icon(Icons.send_rounded),
              label: Text(_isPosting ? '發布中...' : '發布消息'),
              style: ElevatedButton.styleFrom(backgroundColor: Colors.deepPurple, foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 13),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10))),
            )),
          ]),
        ),
        const SizedBox(height: 20),

        // 已發布列表
        Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
          Text('已發布消息 (${_announcements.length})', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
          IconButton(icon: const Icon(Icons.refresh, color: Colors.deepPurple), onPressed: _loadAnnouncements),
        ]),
        const SizedBox(height: 8),

        if (_isLoading)
          const Center(child: Padding(padding: EdgeInsets.all(20), child: CircularProgressIndicator()))
        else if (_announcements.isEmpty)
          Center(child: Padding(padding: const EdgeInsets.all(20), child: Column(children: [
            Icon(Icons.campaign_outlined, color: Colors.grey[300], size: 48),
            const SizedBox(height: 8),
            Text('暫無消息', style: TextStyle(color: Colors.grey[400])),
          ])))
        else
          ...(_announcements.map((ann) {
            final category = ann['category'] ?? 'general';
            final catStyle = _categories[category] ?? _categories['general']!;
            final color = catStyle['color'] as Color;
            return Card(
              elevation: 1, margin: const EdgeInsets.only(bottom: 10),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12),
                  side: BorderSide(color: color.withOpacity(0.3), width: 1)),
              child: Padding(padding: const EdgeInsets.all(14), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  Container(padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(color: color.withOpacity(0.1), borderRadius: BorderRadius.circular(8)),
                    child: Text(catStyle['label'] as String, style: TextStyle(color: color, fontSize: 11, fontWeight: FontWeight.bold))),
                  const Spacer(),
                  Text(_formatDate(ann['createdAt']), style: TextStyle(color: Colors.grey[400], fontSize: 11)),
                  const SizedBox(width: 6),
                  GestureDetector(
                    onTap: () => _deleteAnnouncement(ann['annId'], ann['title'] ?? ''),
                    child: const Icon(Icons.delete_outline, color: Colors.red, size: 20)),
                ]),
                const SizedBox(height: 8),
                Text(ann['title'] ?? '', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
                const SizedBox(height: 4),
                Text(ann['content'] ?? '', maxLines: 2, overflow: TextOverflow.ellipsis,
                    style: TextStyle(color: Colors.grey[600], fontSize: 13, height: 1.4)),
              ])),
            );
          }).toList()),
      ]),
    );
  }
}