import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../providers/user_provider.dart';
import '../../services/api_service.dart';
import '../auth/login_page.dart';

class ProfilePage extends StatefulWidget {
  const ProfilePage({super.key});

  @override
  State<ProfilePage> createState() => _ProfilePageState();
}

class _ProfilePageState extends State<ProfilePage>
    with SingleTickerProviderStateMixin {
  final _formKey = GlobalKey<FormState>();
  late TextEditingController _fNameController;
  late TextEditingController _nNameController;
  late TextEditingController _telController;
  late TextEditingController _addressController;

  // 密碼相關控制器
  final TextEditingController _currentPasswordController =
  TextEditingController();
  final TextEditingController _newPasswordController = TextEditingController();
  final TextEditingController _confirmNewPasswordController =
  TextEditingController();
  bool _isObscureCurrent = true;
  bool _isObscureNew = true;
  bool _isObscureConfirm = true;

  // 模式控制
  bool _isEditMode = false;
  bool _isPasswordExpanded = false;

  bool _isUpdatingProfile = false;
  bool _isChangingPassword = false;

  // 動畫控制器（密碼展開）
  late AnimationController _passwordAnimController;
  late Animation<double> _passwordAnimation;

  @override
  void initState() {
    super.initState();
    final userProvider = Provider.of<UserProvider>(context, listen: false);
    _fNameController = TextEditingController(text: userProvider.fName);
    _nNameController = TextEditingController(text: userProvider.nName);
    _telController = TextEditingController(text: userProvider.tel);
    _addressController = TextEditingController(text: userProvider.address);

    _passwordAnimController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 300),
    );
    _passwordAnimation = CurvedAnimation(
      parent: _passwordAnimController,
      curve: Curves.easeInOut,
    );
  }

  @override
  void dispose() {
    _fNameController.dispose();
    _nNameController.dispose();
    _telController.dispose();
    _addressController.dispose();
    _currentPasswordController.dispose();
    _newPasswordController.dispose();
    _confirmNewPasswordController.dispose();
    _passwordAnimController.dispose();
    super.dispose();
  }

  void _togglePasswordSection() {
    setState(() => _isPasswordExpanded = !_isPasswordExpanded);
    if (_isPasswordExpanded) {
      _passwordAnimController.forward();
    } else {
      _passwordAnimController.reverse();
      // 收起時清空欄位
      _currentPasswordController.clear();
      _newPasswordController.clear();
      _confirmNewPasswordController.clear();
    }
  }

  void _enterEditMode() {
    setState(() => _isEditMode = true);
  }

  void _cancelEditMode() {
    // 取消時還原原始資料
    final userProvider = Provider.of<UserProvider>(context, listen: false);
    _fNameController.text = userProvider.fName;
    _nNameController.text = userProvider.nName;
    _telController.text = userProvider.tel;
    _addressController.text = userProvider.address;
    setState(() => _isEditMode = false);
  }

  Future<void> _updateProfile() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _isUpdatingProfile = true);

    final userProvider = Provider.of<UserProvider>(context, listen: false);
    final result = await ApiService.updateProfile(
      mId: userProvider.mId,
      fName: _fNameController.text,
      nName: _nNameController.text,
      tel: _telController.text,
      address: _addressController.text,
    );

    if (mounted) {
      setState(() {
        _isUpdatingProfile = false;
        if (result['success'] == true) _isEditMode = false;
      });
      if (result['success'] == true) {
        await userProvider.updateUserProfile(result['user']);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text("✅ 個人資料已更新！"),
            backgroundColor: Colors.green,
          ),
        );
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(result['message'] ?? "更新失敗"),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  Future<void> _changePassword() async {
    if (_currentPasswordController.text.isEmpty ||
        _newPasswordController.text.isEmpty ||
        _confirmNewPasswordController.text.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("請填寫所有密碼欄位")),
      );
      return;
    }
    if (_newPasswordController.text != _confirmNewPasswordController.text) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("新密碼與確認密碼不一致")),
      );
      return;
    }

    setState(() => _isChangingPassword = true);
    final userProvider = Provider.of<UserProvider>(context, listen: false);
    final result = await ApiService.changePassword(
      mId: userProvider.mId,
      currentPassword: _currentPasswordController.text,
      newPassword: _newPasswordController.text,
    );

    if (mounted) {
      setState(() => _isChangingPassword = false);
      if (result['success'] == true) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text("✅ 密碼已成功更改！"),
            backgroundColor: Colors.green,
          ),
        );
        _togglePasswordSection(); // 成功後自動收起
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(result['message'] ?? "更改密碼失敗"),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  Future<void> _logout() async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('確認登出'),
        content: const Text('你確定要登出嗎？'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('取消')),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red,
                foregroundColor: Colors.white),
            child: const Text('登出'),
          ),
        ],
      ),
    );
    if (confirm != true) return;

    await Provider.of<UserProvider>(context, listen: false).logout();
    if (mounted) {
      Navigator.pushAndRemoveUntil(
        context,
        MaterialPageRoute(builder: (_) => const LoginPage()),
            (Route<dynamic> route) => false,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final userProvider = Provider.of<UserProvider>(context);
    final primaryColor = Theme.of(context).primaryColor;

    return Scaffold(
      backgroundColor: const Color(0xFFF4F7FE),
      appBar: AppBar(
        title: const Text("個人資料"),
        elevation: 0,
        backgroundColor: Colors.white,
        foregroundColor: Colors.black87,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // ── 頭像區塊 ──────────────────────────────────
            Center(
              child: Column(
                children: [
                  CircleAvatar(
                    radius: 44,
                    backgroundColor: primaryColor.withOpacity(0.12),
                    child: Text(
                      userProvider.fName.isNotEmpty
                          ? userProvider.fName[0].toUpperCase()
                          : 'U',
                      style: TextStyle(
                        fontSize: 36,
                        fontWeight: FontWeight.bold,
                        color: primaryColor,
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  Text(
                    "${userProvider.fName} ${userProvider.nName}",
                    style: const TextStyle(
                        fontSize: 22, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    userProvider.email,
                    style:
                    const TextStyle(fontSize: 14, color: Colors.grey),
                  ),
                  const SizedBox(height: 6),
                  // mId badge
                  Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 12, vertical: 4),
                    decoration: BoxDecoration(
                      color: primaryColor.withOpacity(0.08),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      'ID: ${userProvider.mId}',
                      style: TextStyle(
                          fontSize: 12,
                          color: primaryColor,
                          fontWeight: FontWeight.w500),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 28),

            // ── 個人資料區塊 ───────────────────────────────
            _SectionCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // 標題行 + 編輯按鈕
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Row(children: [
                        Icon(Icons.person, color: primaryColor, size: 20),
                        const SizedBox(width: 8),
                        Text(
                          '個人資料',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                            color: primaryColor,
                          ),
                        ),
                      ]),
                      // 編輯 / 取消 按鈕
                      if (!_isEditMode)
                        TextButton.icon(
                          onPressed: _enterEditMode,
                          icon: const Icon(Icons.edit, size: 16),
                          label: const Text('編輯'),
                          style: TextButton.styleFrom(
                              foregroundColor: primaryColor),
                        )
                      else
                        TextButton.icon(
                          onPressed: _cancelEditMode,
                          icon: const Icon(Icons.close, size: 16),
                          label: const Text('取消'),
                          style: TextButton.styleFrom(
                              foregroundColor: Colors.grey[600]),
                        ),
                    ],
                  ),

                  // 非編輯模式：只顯示資料
                  if (!_isEditMode) ...[
                    const SizedBox(height: 12),
                    _InfoRow(label: '全名', value: userProvider.fName),
                    _InfoRow(label: '暱稱', value: userProvider.nName),
                    _InfoRow(label: '電話', value: userProvider.tel),
                    _InfoRow(label: '地址', value: userProvider.address),
                  ],

                  // 編輯模式：顯示 TextField
                  if (_isEditMode) ...[
                    const SizedBox(height: 16),
                    Form(
                      key: _formKey,
                      child: Column(children: [
                        _buildTextField(
                          controller: _fNameController,
                          label: '全名 (Full Name)',
                          icon: Icons.badge_outlined,
                          validator: (v) =>
                          v!.isEmpty ? '全名不能為空' : null,
                        ),
                        const SizedBox(height: 14),
                        _buildTextField(
                          controller: _nNameController,
                          label: '暱稱 (Nickname)',
                          icon: Icons.face_outlined,
                          validator: (v) =>
                          v!.isEmpty ? '暱稱不能為空' : null,
                        ),
                        const SizedBox(height: 14),
                        _buildTextField(
                          controller: _telController,
                          label: '電話 (Phone)',
                          icon: Icons.phone_outlined,
                          keyboardType: TextInputType.phone,
                          validator: (v) =>
                          v!.isEmpty ? '電話不能為空' : null,
                        ),
                        const SizedBox(height: 14),
                        _buildTextField(
                          controller: _addressController,
                          label: '地址 (Address)',
                          icon: Icons.home_outlined,
                          maxLines: 2,
                          validator: (v) =>
                          v!.isEmpty ? '地址不能為空' : null,
                        ),
                        const SizedBox(height: 20),
                        SizedBox(
                          width: double.infinity,
                          child: ElevatedButton.icon(
                            onPressed: _isUpdatingProfile
                                ? null
                                : _updateProfile,
                            icon: _isUpdatingProfile
                                ? const SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Colors.white),
                            )
                                : const Icon(Icons.save),
                            label: Text(_isUpdatingProfile
                                ? '儲存中...'
                                : '儲存修改'),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: primaryColor,
                              foregroundColor: Colors.white,
                              padding: const EdgeInsets.symmetric(
                                  vertical: 14),
                              shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(10)),
                            ),
                          ),
                        ),
                      ]),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 16),

            // ── 更改密碼區塊 ───────────────────────────────
            _SectionCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // 標題行 + 展開按鈕
                  InkWell(
                    onTap: _togglePasswordSection,
                    borderRadius: BorderRadius.circular(8),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Row(children: [
                          Icon(Icons.lock_outline,
                              color: Colors.orange[700], size: 20),
                          const SizedBox(width: 8),
                          Text(
                            '更改密碼',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                              color: Colors.orange[700],
                            ),
                          ),
                        ]),
                        AnimatedRotation(
                          turns: _isPasswordExpanded ? 0.5 : 0,
                          duration: const Duration(milliseconds: 300),
                          child: Icon(Icons.keyboard_arrow_down,
                              color: Colors.orange[700]),
                        ),
                      ],
                    ),
                  ),

                  // 展開的密碼表單
                  SizeTransition(
                    sizeFactor: _passwordAnimation,
                    child: Column(
                      children: [
                        const SizedBox(height: 16),
                        _buildPasswordField(
                          controller: _currentPasswordController,
                          label: '現有密碼',
                          isObscure: _isObscureCurrent,
                          onToggle: () => setState(
                                  () => _isObscureCurrent = !_isObscureCurrent),
                        ),
                        const SizedBox(height: 14),
                        _buildPasswordField(
                          controller: _newPasswordController,
                          label: '新密碼',
                          isObscure: _isObscureNew,
                          onToggle: () => setState(
                                  () => _isObscureNew = !_isObscureNew),
                        ),
                        const SizedBox(height: 14),
                        _buildPasswordField(
                          controller: _confirmNewPasswordController,
                          label: '確認新密碼',
                          isObscure: _isObscureConfirm,
                          onToggle: () => setState(
                                  () => _isObscureConfirm = !_isObscureConfirm),
                        ),
                        const SizedBox(height: 20),
                        SizedBox(
                          width: double.infinity,
                          child: ElevatedButton.icon(
                            onPressed: _isChangingPassword
                                ? null
                                : _changePassword,
                            icon: _isChangingPassword
                                ? const SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Colors.white),
                            )
                                : const Icon(Icons.lock_reset),
                            label: Text(_isChangingPassword
                                ? '更改中...'
                                : '確認更改密碼'),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: Colors.orange[700],
                              foregroundColor: Colors.white,
                              padding: const EdgeInsets.symmetric(
                                  vertical: 14),
                              shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(10)),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),

            // ── 登出按鈕 ───────────────────────────────────
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: _logout,
                icon: const Icon(Icons.logout),
                label: const Text('登出'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.red,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10)),
                ),
              ),
            ),
            const SizedBox(height: 32),
          ],
        ),
      ),
    );
  }

  // ── Helper Widgets ────────────────────────────────────

  Widget _buildTextField({
    required TextEditingController controller,
    required String label,
    required IconData icon,
    String? Function(String?)? validator,
    TextInputType? keyboardType,
    int maxLines = 1,
  }) {
    return TextFormField(
      controller: controller,
      keyboardType: keyboardType,
      maxLines: maxLines,
      validator: validator,
      decoration: InputDecoration(
        labelText: label,
        prefixIcon: Icon(icon, size: 20),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
        contentPadding:
        const EdgeInsets.symmetric(vertical: 14, horizontal: 12),
      ),
    );
  }

  Widget _buildPasswordField({
    required TextEditingController controller,
    required String label,
    required bool isObscure,
    required VoidCallback onToggle,
  }) {
    return TextField(
      controller: controller,
      obscureText: isObscure,
      decoration: InputDecoration(
        labelText: label,
        prefixIcon: const Icon(Icons.lock_outline, size: 20),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
        contentPadding:
        const EdgeInsets.symmetric(vertical: 14, horizontal: 12),
        suffixIcon: IconButton(
          icon: Icon(isObscure ? Icons.visibility_off : Icons.visibility,
              size: 20),
          onPressed: onToggle,
        ),
      ),
    );
  }
}

// ── 通用 Card 容器 ────────────────────────────────────────
class _SectionCard extends StatelessWidget {
  final Widget child;
  const _SectionCard({required this.child});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.06),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: child,
    );
  }
}

// ── 只讀模式的資料行 ──────────────────────────────────────
class _InfoRow extends StatelessWidget {
  final String label;
  final String value;
  const _InfoRow({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 7),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 52,
            child: Text(
              label,
              style: TextStyle(
                  fontSize: 13,
                  color: Colors.grey[500],
                  fontWeight: FontWeight.w500),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              value.isNotEmpty ? value : '—',
              style: const TextStyle(fontSize: 14, color: Colors.black87),
            ),
          ),
        ],
      ),
    );
  }
}