part of 'courier_secondary_pages.dart';

class CourierProfilePage extends StatefulWidget {
  const CourierProfilePage({
    required this.service,
    required this.authService,
    super.key,
  });
  final CourierService service;
  final AuthService authService;
  @override
  State<CourierProfilePage> createState() => _CourierProfilePageState();
}

// Mengelola data akun, validasi profil, dan penggantian kata sandi.
class _CourierProfilePageState extends State<CourierProfilePage> {
  Map<String, dynamic>? _profile;
  String? _joined;
  final _nameController = TextEditingController();
  final _usernameController = TextEditingController();
  final _emailController = TextEditingController();
  final _plateController = TextEditingController();
  final _newPasswordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();
  final _profileFormKey = GlobalKey<FormState>();
  final _passwordFormKey = GlobalKey<FormState>();
  String _vehicle = 'pickup_bak';
  bool _editingProfile = false;
  bool _changingPassword = false;
  bool _showNewPassword = false;
  bool _showConfirmPassword = false;
  bool _saving = false;
  bool _loading = true;
  String? _error;
  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final data = await widget.service.fetchCourierProfile();
      if (mounted) {
        setState(() {
          _profile = Map<String, dynamic>.from(data['data'] as Map);
          _joined = data['joined']?.toString();
          _nameController.text = '${_profile!['full_name'] ?? ''}';
          _usernameController.text = '${_profile!['username'] ?? ''}';
          _emailController.text = '${_profile!['email'] ?? ''}';
          _plateController.text = '${_profile!['plate_number'] ?? ''}';
          _vehicle = '${_profile!['vehicle_type'] ?? 'pickup_bak'}';
          _loading = false;
          _error = null;
        });
      }
    } on ApiException catch (error) {
      final message = await widget.service.userFacingError(error);
      if (mounted) {
        setState(() {
          _loading = false;
          _error = message;
        });
        _message(message);
      }
    } catch (_) {
      if (mounted) {
        const message =
            'Profil kurir gagal dimuat. Periksa koneksi lalu coba lagi.';
        setState(() {
          _loading = false;
          _error = message;
        });
        _message(message);
      }
    }
  }

  void _message(String s) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(s)));

  @override
  void dispose() {
    _nameController.dispose();
    _usernameController.dispose();
    _emailController.dispose();
    _plateController.dispose();
    _newPasswordController.dispose();
    _confirmPasswordController.dispose();
    super.dispose();
  }

  // Format tanggal bergabung dengan nama bulan berbahasa Indonesia.
  String get _joinedLabel {
    final date = DateTime.tryParse(_joined ?? '');
    if (date == null) return 'Bergabung';
    const months = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'Mei',
      'Jun',
      'Jul',
      'Agu',
      'Sep',
      'Okt',
      'Nov',
      'Des',
    ];
    return 'Bergabung ${date.day} ${months[date.month - 1]} ${date.year}';
  }

  // Tombol simpan aktif hanya bila ada nilai profil yang benar-benar berubah.
  bool get _profileChanged {
    final profile = _profile;
    if (profile == null) return false;
    return _nameController.text.trim() !=
            (profile['full_name'] ?? '').toString().trim() ||
        _usernameController.text.trim() !=
            (profile['username'] ?? '').toString().trim() ||
        _emailController.text.trim() !=
            (profile['email'] ?? '').toString().trim() ||
        _plateController.text.trim() !=
            (profile['plate_number'] ?? '').toString().trim() ||
        _vehicle != (profile['vehicle_type'] ?? 'pickup_bak').toString();
  }

  // Gabungkan validasi field untuk menentukan kesiapan simpan profil.
  bool get _profileValid =>
      _validateName(_nameController.text) == null &&
      _validateUsername(_usernameController.text) == null &&
      _validateEmail(_emailController.text) == null &&
      _validatePlate(_plateController.text) == null &&
      _vehicle.isNotEmpty;

  // Kata sandi baru dan konfirmasi harus valid sebelum permintaan dikirim.
  bool get _passwordValid =>
      _validateNewPassword(_newPasswordController.text) == null &&
      _validatePasswordConfirmation(_confirmPasswordController.text) == null;

  // Validator menjaga format data sebelum tombol simpan dapat digunakan.
  String? _validateName(String? value) {
    final name = value?.trim() ?? '';
    if (name.isEmpty) return 'Nama lengkap wajib diisi.';
    if (name.length > 150) return 'Nama lengkap maksimal 150 karakter.';
    if (!RegExp(r"^[\p{L}][\p{L}\s'.-]*$", unicode: true).hasMatch(name)) {
      return 'Nama lengkap hanya boleh berisi huruf, spasi, tanda hubung, apostrof, atau titik.';
    }
    return null;
  }

  // Username mengikuti karakter yang diterima backend Django.
  String? _validateUsername(String? value) {
    final username = value?.trim() ?? '';
    if (username.isEmpty) return 'Username wajib diisi.';
    if (username.length > 150) return 'Username maksimal 150 karakter.';
    if (!RegExp(r'^[\p{L}\p{N}_@.+-]+$', unicode: true).hasMatch(username)) {
      return 'Username hanya boleh berisi huruf, angka, dan karakter . _ @ + -.';
    }
    return null;
  }

  // Tolak email kosong atau tanpa format alamat yang wajar.
  String? _validateEmail(String? value) {
    final email = value?.trim() ?? '';
    if (email.isEmpty) return 'Email wajib diisi.';
    if (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(email)) {
      return 'Format email tidak valid.';
    }
    return null;
  }

  // Validasi pola plat Indonesia sederhana sebelum dikirim ke server.
  String? _validatePlate(String? value) {
    final plate = value?.trim() ?? '';
    if (plate.isEmpty) return 'Plat nomor wajib diisi.';
    if (!RegExp(r'^[A-Za-z]{1,2}\s?\d{1,4}\s?[A-Za-z]{0,3}$').hasMatch(plate)) {
      return 'Format plat nomor tidak valid. Contoh: B 1234 KZT.';
    }
    return null;
  }

  // Kata sandi baru harus cukup panjang; server mengecek agar tidak sama dengan sandi sebelumnya.
  String? _validateNewPassword(String? value) {
    final password = value ?? '';
    if (password.isEmpty) return 'Kata sandi baru wajib diisi.';
    if (password.length < 8) return 'Kata sandi minimal 8 karakter.';
    return null;
  }

  // Konfirmasi harus sama persis dengan kata sandi baru.
  String? _validatePasswordConfirmation(String? value) {
    if (value == null || value.isEmpty) {
      return 'Konfirmasi kata sandi wajib diisi.';
    }
    if (value != _newPasswordController.text) {
      return 'Kata sandi baru tidak sama.';
    }
    return null;
  }

  // Simpan profil ke server lalu segarkan data akun aktif.
  Future<void> _saveProfile() async {
    if (!(_profileFormKey.currentState?.validate() ?? false) ||
        !_profileChanged) {
      return;
    }
    setState(() => _saving = true);
    try {
      await widget.service.updateCourierProfile({
        'full_name': _nameController.text,
        'username': _usernameController.text,
        'email': _emailController.text,
        'plate_number': _plateController.text,
        'vehicle_type': _vehicle,
      });
      await widget.authService.fetchProfile();
      if (!mounted) return;
      setState(() {
        _editingProfile = false;
        _saving = false;
      });
      _message('Profil diperbarui.');
      await _load();
    } catch (e) {
      if (mounted) setState(() => _saving = false);
      _message(await widget.service.userFacingError(e));
    }
  }

  // Kirim kata sandi baru setelah validasi dan konfirmasi lolos.
  Future<void> _savePassword() async {
    if (!(_passwordFormKey.currentState?.validate() ?? false)) return;
    setState(() => _saving = true);
    try {
      await widget.service.changePassword({
        'new_password1': _newPasswordController.text,
        'new_password2': _confirmPasswordController.text,
      });
      if (!mounted) return;
      setState(() {
        _changingPassword = false;
        _saving = false;
      });
      _newPasswordController.clear();
      _confirmPasswordController.clear();
      // Kolom yang baru dikosongkan jangan langsung dianggap salah isi.
      _passwordFormKey.currentState?.reset();
      _message('Kata sandi berhasil diganti.');
    } catch (e) {
      if (mounted) setState(() => _saving = false);
      _message(await widget.service.userFacingError(e));
    }
  }

  // Pilih foto dari galeri lalu unggah; pembatalan tidak mengubah profil.
  Future<void> _photo() async {
    final file = await ImagePicker().pickImage(
      source: ImageSource.gallery,
      imageQuality: 82,
    );
    if (file == null) return;
    try {
      final result = await widget.service.uploadProfilePhoto(
        bytes: await file.readAsBytes(),
        filename: file.name,
      );
      if (mounted) {
        setState(
          () => _profile = {...?_profile, 'photo_url': result['photo_url']},
        );
      }
    } catch (e) {
      _message(await widget.service.userFacingError(e));
    }
  }

  // Minta konfirmasi sebelum menghapus sesi dan kembali ke halaman awal.
  Future<void> _logout() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Keluar dari akun?'),
        content: const Text('Kamu perlu masuk kembali untuk membuka profil.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Keluar'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    final result = await widget.authService.logout();
    if (!mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(
        builder: (_) => WelcomePage(
          authService: widget.authService,
          skipSessionCheck: true,
        ),
      ),
      (_) => false,
    );
    messenger.showSnackBar(
      SnackBar(content: Text(logoutResultMessage(result))),
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = _profile ?? {};
    final fullName = '${p['display_name'] ?? 'Kurir'}';
    final initials = fullName
        .split(RegExp(r'\s+'))
        .where((part) => part.isNotEmpty)
        .take(2)
        .map((part) => part[0].toUpperCase())
        .join();
    final photoUrl = p['photo_url']?.toString() ?? '';
    final photo = photoUrl.isEmpty
        ? null
        : NetworkImage('${widget.authService.apiClient.baseUrl}$photoUrl');
    final approved = p['is_approved'] == true;
    final media = MediaQuery.of(context);
    final responsiveScale = (media.size.width / 390)
        .clamp(0.92, 1.08)
        .toDouble();
    final platformScale = media.textScaler.scale(14) / 14;
    return Scaffold(
      backgroundColor: _bg,
      body: SafeArea(
        child: Center(
          child: MediaQuery(
            data: media.copyWith(
              textScaler: TextScaler.linear(platformScale * responsiveScale),
            ),
            child: _loading && _profile == null
                ? const Center(child: CircularProgressIndicator(color: _green))
                : _error != null && _profile == null
                ? Padding(
                    padding: const EdgeInsets.all(18),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        _CourierErrorRetryCard(
                          message: _error!,
                          onRetry: _load,
                        ),
                        const SizedBox(height: 12),
                        SizedBox(
                          width: double.infinity,
                          height: 48,
                          child: FilledButton.icon(
                            onPressed: _logout,
                            icon: const Icon(Icons.logout),
                            label: const Text('Keluar'),
                            style: FilledButton.styleFrom(
                              backgroundColor: const Color(0xFFFCE9E8),
                              foregroundColor: const Color(0xFFB3261E),
                              elevation: 0,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(14),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 4),
                        DeleteAccountAction(authService: widget.authService),
                      ],
                    ),
                  )
                : ListView(
                    padding: const EdgeInsets.fromLTRB(18, 18, 18, 26),
                    children: [
                      const Text(
                        'Profil & Pengaturan',
                        style: TextStyle(
                          color: _ink,
                          fontSize: 21,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 14),
                      if (_loading) const LinearProgressIndicator(),
                      if (_error != null)
                        _CourierErrorRetryCard(
                          message: _error!,
                          onRetry: _load,
                        ),
                      _profileCard(
                        child: Row(
                          children: [
                            GestureDetector(
                              onTap: _photo,
                              child: CircleAvatar(
                                radius: 31,
                                backgroundColor: _green,
                                backgroundImage: photo,
                                child: photo == null
                                    ? Text(
                                        initials.isEmpty ? 'K' : initials,
                                        style: const TextStyle(
                                          color: Colors.white,
                                          fontSize: 18,
                                          fontWeight: FontWeight.w800,
                                        ),
                                      )
                                    : null,
                              ),
                            ),
                            const SizedBox(width: 13),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    fullName,
                                    style: TextStyle(
                                      color: _ink,
                                      fontSize: 17,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                  const SizedBox(height: 3),
                                  Text(
                                    'Kurir Lapangan · $_joinedLabel',
                                    style: TextStyle(
                                      color: _muted,
                                      fontSize: 12,
                                    ),
                                  ),
                                  const SizedBox(height: 6),
                                  if (approved)
                                    const _VerifiedBadge()
                                  else
                                    const _ProfileBadge(
                                      label: 'Menunggu verifikasi',
                                      color: Color(0xFFF0A32F),
                                    ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 12),
                      _profileCard(
                        child: Column(
                          children: [
                            _profileInfo('Email', p['email']),
                            _profileInfo('Plat Nomor', p['plate_number']),
                            _profileInfo('Armada', p['vehicle_label']),
                            _profileInfo(
                              'Status',
                              p['duty_label'],
                              valueColor: _green,
                              statusBadge: true,
                              last: true,
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 18),
                      const Text(
                        'Akun & Keamanan',
                        style: TextStyle(
                          color: _muted,
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 9),
                      _securityExpansion(
                        icon: Icons.person_outline,
                        title: 'Edit Profil',
                        subtitle: 'Nama, email, plat nomor, dan jenis armada',
                        expanded: _editingProfile,
                        onChanged: (value) =>
                            setState(() => _editingProfile = value),
                        child: Form(
                          key: _profileFormKey,
                          autovalidateMode: AutovalidateMode.onUserInteraction,
                          child: Column(
                            children: [
                              _profileInput(
                                'Nama lengkap',
                                _nameController,
                                validator: _validateName,
                              ),
                              _profileInput(
                                'Username',
                                _usernameController,
                                validator: _validateUsername,
                              ),
                              _profileInput(
                                'Email',
                                _emailController,
                                keyboardType: TextInputType.emailAddress,
                                validator: _validateEmail,
                              ),
                              _profileInput(
                                'Plat nomor',
                                _plateController,
                                validator: _validatePlate,
                              ),
                              DropdownButtonFormField<String>(
                                initialValue: _vehicle,
                                decoration: _profileInputDecoration(
                                  'Jenis armada',
                                ),
                                validator: (value) =>
                                    value == null || value.isEmpty
                                    ? 'Jenis armada wajib dipilih.'
                                    : null,
                                items: const [
                                  DropdownMenuItem(
                                    value: 'pickup_bak',
                                    child: Text(
                                      'Pickup Bak',
                                      style: TextStyle(
                                        color: _ink,
                                        fontFamily:
                                            GreenLoopTypography.fontFamily,
                                        fontSize: 13,
                                        height: 1.3,
                                        fontWeight: FontWeight.w400,
                                      ),
                                    ),
                                  ),
                                  DropdownMenuItem(
                                    value: 'motor_box',
                                    child: Text(
                                      'Motor Box',
                                      style: TextStyle(
                                        color: _ink,
                                        fontFamily:
                                            GreenLoopTypography.fontFamily,
                                        fontSize: 13,
                                        height: 1.3,
                                        fontWeight: FontWeight.w400,
                                      ),
                                    ),
                                  ),
                                ],
                                style: const TextStyle(
                                  fontFamily: GreenLoopTypography.fontFamily,
                                  color: _ink,
                                  fontSize: 13,
                                  height: 1.3,
                                  fontWeight: FontWeight.w400,
                                ),
                                onChanged: (value) => setState(
                                  () => _vehicle = value ?? _vehicle,
                                ),
                              ),
                              const SizedBox(height: 12),
                              _profileSubmit(
                                'Simpan Perubahan',
                                _saveProfile,
                                enabled: _profileChanged && _profileValid,
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 8),
                      _securityExpansion(
                        icon: Icons.lock_outline,
                        title: 'Ganti Kata Sandi',
                        subtitle: 'Gunakan kata sandi yang kuat',
                        expanded: _changingPassword,
                        onChanged: (value) =>
                            setState(() => _changingPassword = value),
                        child: Form(
                          key: _passwordFormKey,
                          autovalidateMode: AutovalidateMode.onUserInteraction,
                          child: Column(
                            children: [
                              _passwordInput(
                                'Kata sandi baru',
                                _newPasswordController,
                                validator: _validateNewPassword,
                                visible: _showNewPassword,
                                onToggle: () => setState(
                                  () => _showNewPassword = !_showNewPassword,
                                ),
                              ),
                              _passwordInput(
                                'Ulangi kata sandi baru',
                                _confirmPasswordController,
                                validator: _validatePasswordConfirmation,
                                visible: _showConfirmPassword,
                                onToggle: () => setState(
                                  () => _showConfirmPassword =
                                      !_showConfirmPassword,
                                ),
                              ),
                              const SizedBox(height: 12),
                              _profileSubmit(
                                'Ganti Kata Sandi',
                                _savePassword,
                                enabled: _passwordValid,
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 14),
                      SizedBox(
                        width: double.infinity,
                        height: 48,
                        child: FilledButton.icon(
                          onPressed: _logout,
                          icon: const Icon(Icons.logout),
                          label: const Text('Keluar'),
                          style: FilledButton.styleFrom(
                            backgroundColor: const Color(0xFFFCE9E8),
                            foregroundColor: const Color(0xFFB3261E),
                            elevation: 0,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 4),
                      DeleteAccountAction(authService: widget.authService),
                    ],
                  ),
          ),
        ),
      ),
    );
  }

  Widget _profileCard({required Widget child}) => Container(
    padding: const EdgeInsets.all(15),
    decoration: BoxDecoration(
      color: Colors.white,
      border: Border.all(color: const Color(0xFFC0CCBB)),
      borderRadius: BorderRadius.circular(18),
    ),
    child: child,
  );

  Widget _profileInfo(
    String label,
    dynamic value, {
    Color valueColor = _ink,
    bool statusBadge = false,
    bool last = false,
  }) => Padding(
    padding: EdgeInsets.only(bottom: last ? 0 : 12),
    child: Row(
      children: [
        Text(label, style: const TextStyle(color: _muted, fontSize: 13)),
        const SizedBox(width: 12),
        Expanded(
          child: Align(
            alignment: Alignment.centerRight,
            child: statusBadge
                ? Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFFEAF5EC),
                      borderRadius: BorderRadius.circular(18),
                    ),
                    child: Text(
                      '${value ?? '—'}',
                      textAlign: TextAlign.right,
                      style: TextStyle(
                        color: valueColor,
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  )
                : Text(
                    '${value ?? '—'}',
                    textAlign: TextAlign.right,
                    style: TextStyle(
                      color: valueColor,
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
          ),
        ),
      ],
    ),
  );

  Widget _securityExpansion({
    required IconData icon,
    required String title,
    required String subtitle,
    required bool expanded,
    required ValueChanged<bool> onChanged,
    required Widget child,
  }) => Container(
    decoration: BoxDecoration(
      color: Colors.white,
      border: Border.all(color: expanded ? _green : const Color(0xFFC0CCBB)),
      borderRadius: BorderRadius.circular(17),
    ),
    child: Material(
      color: Colors.transparent,
      borderRadius: BorderRadius.circular(17),
      clipBehavior: Clip.antiAlias,
      child: Theme(
        data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
        child: ExpansionTile(
          initiallyExpanded: expanded,
          onExpansionChanged: onChanged,
          tilePadding: const EdgeInsets.symmetric(horizontal: 13, vertical: 4),
          // Ruang di atas untuk label kolom pertama yang mengambang.
          childrenPadding: const EdgeInsets.fromLTRB(14, 8, 14, 14),
          leading: Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: _bg,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(icon, color: _green, size: 21),
          ),
          title: Text(
            title,
            style: const TextStyle(
              color: _ink,
              fontSize: 13,
              fontWeight: FontWeight.w700,
            ),
          ),
          subtitle: Text(
            subtitle,
            style: const TextStyle(color: _muted, fontSize: 11),
          ),
          children: [child],
        ),
      ),
    ),
  );

  InputDecoration _profileInputDecoration(String label) => InputDecoration(
    labelText: label,
    labelStyle: const TextStyle(color: _muted, fontSize: 12),
    floatingLabelStyle: const TextStyle(color: _green, fontSize: 12),
    isDense: false,
    filled: true,
    fillColor: Colors.white,
    contentPadding: const EdgeInsets.symmetric(horizontal: 13, vertical: 18),
    border: OutlineInputBorder(
      borderRadius: BorderRadius.circular(12),
      borderSide: const BorderSide(color: Color(0xFFC0CCBB)),
    ),
    enabledBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(12),
      borderSide: const BorderSide(color: Color(0xFFC0CCBB)),
    ),
  );

  // Field profil berbagi dekorasi dan validator dari halaman pemanggil.
  Widget _profileInput(
    String label,
    TextEditingController controller, {
    TextInputType? keyboardType,
    String? Function(String?)? validator,
  }) => Padding(
    padding: const EdgeInsets.only(bottom: 10),
    child: TextFormField(
      controller: controller,
      keyboardType: keyboardType,
      validator: validator,
      onChanged: (_) => setState(() {}),
      textAlignVertical: TextAlignVertical.center,
      style: GreenLoopTypography.style(
        13,
        FontWeight.w400,
        height: 1.3,
        color: _ink,
      ),
      decoration: _profileInputDecoration(label),
    ),
  );

  // Field kata sandi menyatukan toggle tampil/sembunyi dan validasi input.
  Widget _passwordInput(
    String label,
    TextEditingController controller, {
    required bool visible,
    required VoidCallback onToggle,
    String? Function(String?)? validator,
  }) => Padding(
    padding: const EdgeInsets.only(bottom: 10),
    child: TextFormField(
      controller: controller,
      obscureText: !visible,
      validator: validator,
      onChanged: (_) => setState(() {}),
      textAlignVertical: TextAlignVertical.center,
      style: GreenLoopTypography.style(
        13,
        FontWeight.w400,
        height: 1.3,
        color: _ink,
      ),
      decoration: _profileInputDecoration(label).copyWith(
        suffixIcon: IconButton(
          onPressed: onToggle,
          tooltip: visible ? 'Sembunyikan kata sandi' : 'Tampilkan kata sandi',
          icon: Icon(
            visible ? Icons.visibility_off_outlined : Icons.visibility_outlined,
            color: _muted,
            size: 18,
          ),
        ),
      ),
    ),
  );

  Widget _profileSubmit(
    String label,
    VoidCallback onPressed, {
    bool enabled = true,
  }) => SizedBox(
    width: double.infinity,
    height: 45,
    child: FilledButton(
      onPressed: _saving || !enabled ? null : onPressed,
      style: FilledButton.styleFrom(
        backgroundColor: _green,
        disabledBackgroundColor: const Color(0xFFD4DAD4),
        disabledForegroundColor: Colors.white,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
      child: Text(
        label,
        style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
      ),
    ),
  );
}

class _ProfileBadge extends StatelessWidget {
  const _ProfileBadge({required this.label, required this.color});
  final String label;
  final Color color;
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
    decoration: BoxDecoration(
      color: color,
      borderRadius: BorderRadius.circular(20),
    ),
    child: Text(
      label,
      style: const TextStyle(
        color: Colors.white,
        fontSize: 10,
        fontWeight: FontWeight.w700,
      ),
    ),
  );
}

class _VerifiedBadge extends StatelessWidget {
  const _VerifiedBadge();
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
    decoration: BoxDecoration(
      color: _bg,
      borderRadius: BorderRadius.circular(20),
    ),
    child: const Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(Icons.verified_user_outlined, size: 13, color: _green),
        SizedBox(width: 4),
        Text(
          'Terverifikasi',
          style: TextStyle(
            color: _green,
            fontSize: 10,
            fontWeight: FontWeight.w700,
          ),
        ),
      ],
    ),
  );
}
