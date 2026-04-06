// Path: lib/pages/teacher/teacher_income_page.dart
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

class TeacherIncomePage extends StatefulWidget {
  final String mId;
  final String teacherName;

  const TeacherIncomePage({
    super.key,
    required this.mId,
    required this.teacherName,
  });

  @override
  State<TeacherIncomePage> createState() => _TeacherIncomePageState();
}

class _TeacherIncomePageState extends State<TeacherIncomePage> {
  static const String _apiUrl =
      'http://3.107.205.191/Research/Web/TestFYP/api/get_teacher_income.php';

  String _selectedRange = 'month';
  bool _isLoading = false;

  List<dynamic> _chartData = [];
  List<dynamic> _breakdown = [];
  List<dynamic> _recentTx  = [];
  double _totalIncome = 0;
  int    _totalTx     = 0;

  final Map<String, String> _rangeLabels = {
    'week':  'This Week',
    'month': 'This Month',
    'year':  'This Year',
  };

  IconData _iconFor(String attId) {
    if (attId.startsWith('attG')) return Icons.card_giftcard_rounded;
    if (attId == 'att004')        return Icons.school_rounded;
    if (attId == 'att003')        return Icons.account_balance_wallet_rounded;
    if (attId == 'att001')        return Icons.celebration_rounded;
    if (attId == 'att002')        return Icons.login_rounded;
    if (attId == 'att005')        return Icons.sports_esports_rounded;
    return Icons.monetization_on_rounded;
  }

  Color _colorFor(String attId) {
    if (attId == 'attG01') return const Color(0xFFFFC107);
    if (attId == 'attG02') return const Color(0xFFE91E63);
    if (attId == 'attG03') return const Color(0xFF9C27B0);
    if (attId == 'attG04') return const Color(0xFF2196F3);
    if (attId == 'att004') return const Color(0xFF4CAF50);
    if (attId == 'att003') return const Color(0xFF00BCD4);
    if (attId == 'att001') return const Color(0xFFFF9800);
    if (attId == 'att002') return const Color(0xFF8BC34A);
    if (attId == 'att005') return const Color(0xFF9C27B0);
    return const Color(0xFF607D8B);
  }

  String _emojiFor(String attId) {
    if (attId == 'attG01') return '⭐';
    if (attId == 'attG02') return '❤️';
    if (attId == 'attG03') return '👑';
    if (attId == 'attG04') return '💎';
    if (attId == 'att004') return '📚';
    if (attId == 'att003') return '💰';
    if (attId == 'att001') return '🎉';
    if (attId == 'att002') return '📅';
    if (attId == 'att005') return '🎮';
    return '💵';
  }

  @override
  void initState() {
    super.initState();
    _fetchIncome();
  }

  Future<void> _fetchIncome() async {
    setState(() => _isLoading = true);
    try {
      final response = await http.post(
        Uri.parse(_apiUrl),
        body: {'mId': widget.mId, 'range': _selectedRange},
      ).timeout(const Duration(seconds: 15));

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        if (data['success'] == true) {
          setState(() {
            _chartData   = data['chartData']  ?? [];
            _breakdown   = data['breakdown']  ?? [];
            _recentTx    = data['recentTx']   ?? [];
            _totalIncome = (data['summary']['totalIncome'] as num).toDouble();
            _totalTx     = data['summary']['totalTx']     as int;
          });
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to load: $e'), backgroundColor: Colors.red),
        );
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF4F7FE),
      appBar: AppBar(
        title: Text('${widget.teacherName}\'s Income'),
        backgroundColor: const Color(0xFF4f46e5),
        foregroundColor: Colors.white,
        elevation: 0,
      ),
      body: RefreshIndicator(
        onRefresh: _fetchIncome,
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildRangeSelector(),
              const SizedBox(height: 20),
              _buildSummaryCards(),
              const SizedBox(height: 20),
              _buildBarChart(),
              const SizedBox(height: 20),
              _buildBreakdown(),
              const SizedBox(height: 20),
              _buildRecentTransactions(),
              const SizedBox(height: 20),
            ],
          ),
        ),
      ),
    );
  }

  // ── Range selector ──────────────────────────────────────────
  Widget _buildRangeSelector() {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.05), blurRadius: 10)],
      ),
      padding: const EdgeInsets.all(6),
      child: Row(
        children: _rangeLabels.entries.map((e) {
          final selected = _selectedRange == e.key;
          return Expanded(
            child: GestureDetector(
              onTap: () {
                setState(() => _selectedRange = e.key);
                _fetchIncome();
              },
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                padding: const EdgeInsets.symmetric(vertical: 12),
                decoration: BoxDecoration(
                  color: selected ? const Color(0xFF4f46e5) : Colors.transparent,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  e.value,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: selected ? Colors.white : Colors.grey[600],
                    fontWeight: FontWeight.bold,
                    fontSize: 14,
                  ),
                ),
              ),
            ),
          );
        }).toList(),
      ),
    );
  }

  // ── Summary cards ───────────────────────────────────────────
  Widget _buildSummaryCards() {
    return Row(
      children: [
        Expanded(
          child: _summaryCard(
            icon: Icons.monetization_on_rounded,
            iconColor: Colors.amber,
            bgColor: Colors.amber.withOpacity(0.1),
            label: 'Total Income',
            value: '${_totalIncome.toStringAsFixed(0)} ACoin',
          ),
        ),
        const SizedBox(width: 16),
        Expanded(
          child: _summaryCard(
            icon: Icons.receipt_long_rounded,
            iconColor: const Color(0xFF4f46e5),
            bgColor: const Color(0xFF4f46e5).withOpacity(0.1),
            label: 'Transactions',
            value: '$_totalTx records',
          ),
        ),
      ],
    );
  }

  Widget _summaryCard({
    required IconData icon,
    required Color iconColor,
    required Color bgColor,
    required String label,
    required String value,
  }) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.05), blurRadius: 10, offset: const Offset(0, 4))],
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(color: bgColor, borderRadius: BorderRadius.circular(12)),
          child: Icon(icon, color: iconColor, size: 24),
        ),
        const SizedBox(height: 16),
        Text(label, style: TextStyle(color: Colors.grey[500], fontSize: 12)),
        const SizedBox(height: 4),
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(value,
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Color(0xFF1E293B))),
        ),
      ]),
    );
  }

  // ── Bar chart ───────────────────────────────────────────────
  Widget _buildBarChart() {
    if (_isLoading) {
      return const Center(child: Padding(padding: EdgeInsets.all(40), child: CircularProgressIndicator()));
    }
    if (_chartData.isEmpty) {
      return _emptyCard('No income records for this period');
    }

    final double maxVal = _chartData
        .map((e) => (e['income'] as num).toDouble())
        .fold(0.0, (a, b) => a > b ? a : b);

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.05), blurRadius: 10, offset: const Offset(0, 4))],
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Text('Income Trend',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Color(0xFF1E293B))),
        const SizedBox(height: 20),
        SizedBox(
          height: 180,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: _chartData.map((item) {
              final val   = (item['income'] as num).toDouble();
              final ratio = maxVal > 0 ? val / maxVal : 0.0;
              return Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 3),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      if (val > 0)
                        Text(val.toStringAsFixed(0),
                            style: const TextStyle(fontSize: 9, color: Color(0xFF4f46e5), fontWeight: FontWeight.bold)),
                      const SizedBox(height: 4),
                      AnimatedContainer(
                        duration: const Duration(milliseconds: 600),
                        curve: Curves.easeOut,
                        height: 140 * ratio,
                        decoration: BoxDecoration(
                          gradient: const LinearGradient(
                            colors: [Color(0xFF6366F1), Color(0xFF4338CA)],
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                          ),
                          borderRadius: BorderRadius.circular(6),
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(item['label'] ?? '',
                          style: TextStyle(fontSize: 9, color: Colors.grey[500]),
                          overflow: TextOverflow.ellipsis),
                    ],
                  ),
                ),
              );
            }).toList(),
          ),
        ),
      ]),
    );
  }

  // ── Income breakdown ────────────────────────────────────────
  Widget _buildBreakdown() {
    if (_breakdown.isEmpty) return const SizedBox.shrink();

    final double grandTotal = _breakdown
        .map((e) => (e['total'] as num).toDouble())
        .fold(0.0, (a, b) => a + b);

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.05), blurRadius: 10, offset: const Offset(0, 4))],
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Text('Income Breakdown',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Color(0xFF1E293B))),
        const SizedBox(height: 16),
        ..._breakdown.map((item) {
          final attId    = item['attId']    as String? ?? '';
          final category = item['category'] as String? ?? '';
          final total    = (item['total'] as num).toDouble();
          final cnt      = item['cnt'] as int? ?? 0;
          final ratio    = grandTotal > 0 ? total / grandTotal : 0.0;
          final color    = _colorFor(attId);
          final emoji    = _emojiFor(attId);

          return Padding(
            padding: const EdgeInsets.only(bottom: 16),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Text(emoji, style: const TextStyle(fontSize: 18)),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(category,
                      style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
                      overflow: TextOverflow.ellipsis),
                ),
                Text('$cnt records', style: TextStyle(color: Colors.grey[500], fontSize: 12)),
                const SizedBox(width: 8),
                Text(
                  '+${total.toStringAsFixed(0)}',
                  style: TextStyle(color: color, fontWeight: FontWeight.bold, fontSize: 14),
                ),
              ]),
              const SizedBox(height: 6),
              ClipRRect(
                borderRadius: BorderRadius.circular(4),
                child: LinearProgressIndicator(
                  value: ratio,
                  backgroundColor: color.withOpacity(0.1),
                  valueColor: AlwaysStoppedAnimation<Color>(color),
                  minHeight: 8,
                ),
              ),
              const SizedBox(height: 2),
              Text('${(ratio * 100).toStringAsFixed(1)}%',
                  style: TextStyle(fontSize: 11, color: Colors.grey[400])),
            ]),
          );
        }),
      ]),
    );
  }

  // ── Recent transactions ─────────────────────────────────────
  Widget _buildRecentTransactions() {
    if (_recentTx.isEmpty) return const SizedBox.shrink();

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.05), blurRadius: 10, offset: const Offset(0, 4))],
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Text('Recent Transactions',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Color(0xFF1E293B))),
        const SizedBox(height: 12),
        ..._recentTx.map((item) {
          final attId    = item['attId']       as String? ?? '';
          final category = item['category']    as String? ?? '';
          final val      = (item['transValue'] as num).toDouble();
          final balance  = (item['totalAmont'] as num).toDouble();
          final dateStr  = item['transDate']   as String? ?? '';
          final color    = _colorFor(attId);
          final emoji    = _emojiFor(attId);

          String formattedDate = dateStr;
          try {
            final dt = DateTime.parse(dateStr).toLocal();
            formattedDate =
                '${dt.month}/${dt.day} ${dt.hour.toString().padLeft(2, '0')}:${dt.minute.toString().padLeft(2, '0')}';
          } catch (_) {}

          return Container(
            margin: const EdgeInsets.only(bottom: 10),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: BoxDecoration(
              color: color.withOpacity(0.05),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: color.withOpacity(0.15)),
            ),
            child: Row(children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(color: color.withOpacity(0.15), shape: BoxShape.circle),
                child: Center(child: Text(emoji, style: const TextStyle(fontSize: 18))),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(category,
                      style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
                      overflow: TextOverflow.ellipsis),
                  Text(formattedDate,
                      style: TextStyle(color: Colors.grey[500], fontSize: 11)),
                ]),
              ),
              Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                Text(
                  '+${val.toStringAsFixed(0)}',
                  style: TextStyle(color: color, fontWeight: FontWeight.bold, fontSize: 15),
                ),
                Text(
                  'Balance: ${balance.toStringAsFixed(0)}',
                  style: TextStyle(color: Colors.grey[400], fontSize: 10),
                ),
              ]),
            ]),
          );
        }),
      ]),
    );
  }

  Widget _emptyCard(String msg) {
    return Container(
      padding: const EdgeInsets.all(40),
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(20)),
      child: Center(child: Column(children: [
        Icon(Icons.inbox_rounded, size: 48, color: Colors.grey[300]),
        const SizedBox(height: 12),
        Text(msg, style: TextStyle(color: Colors.grey[400])),
      ])),
    );
  }
}