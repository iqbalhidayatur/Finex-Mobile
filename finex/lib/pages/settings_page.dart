import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../controllers/app_settings_controller.dart';
import '../controllers/auth_controller.dart';
import '../controllers/dashboard_controller.dart';
import '../core/app_colors.dart';
import '../core/app_router.dart';
import '../data/export_file_helper.dart';

class SettingsPage extends StatefulWidget {
  const SettingsPage({super.key, AppSettingsController? controller})
      : _controller = controller;

  final AppSettingsController? _controller;

  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  late final AppSettingsController _controller;
  late final AuthController _auth = AuthController.shared;

  @override
  void initState() {
    super.initState();
    _controller = widget._controller ?? AppSettingsController.shared;
    _controller.ensureInitialized();
    _auth.ensureInitialized();
  }

  void _toast(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }

  Future<void> _openEditProfileDialog() async {
    final account = _auth.currentAccount;
    final result = await showDialog<({String name, String email})>(
      context: context,
      builder: (_) => _EditProfileDialog(
        initialName: account?.name ?? '',
        initialEmail: account?.email ?? '',
      ),
    );

    if (result != null && mounted) {
      final error = await _auth.updateCurrentProfile(
        name: result.name,
        email: result.email,
      );
      if (mounted) {
        _toast(error ?? 'Profil berhasil diperbarui.');
      }
    }
  }

  Future<void> _openChangePasswordDialog() async {
    final result = await showDialog<({String current, String next})>(
      context: context,
      builder: (_) => const _ChangePasswordDialog(),
    );

    if (result != null && mounted) {
      final ok = await _auth.changeCurrentPassword(
        currentPassword: result.current,
        newPassword: result.next,
      );
      if (mounted) {
        _toast(
          ok
              ? 'Password berhasil diubah.'
              : 'Password saat ini tidak sesuai.',
        );
      }
    }
  }

  Future<void> _openChangeAccountSheet() async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetContext) => SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Padding(
                padding: EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                child: Text(
                  'Change Account',
                  style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
                ),
              ),
              ..._auth.loggedInAccounts.map((acc) {
                final active = acc.id == _auth.currentAccount?.id;
                return ListTile(
                  leading: CircleAvatar(
                    backgroundColor: active
                        ? AppColors.primary
                        : AppColors.primary.withValues(alpha: 0.15),
                    child: Icon(
                      Icons.person_outline_rounded,
                      color: active ? Colors.white : AppColors.primary,
                    ),
                  ),
                  title: Text(
                    acc.name,
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  subtitle: Text(acc.email),
                  trailing: active
                      ? const Icon(Icons.check_circle_rounded,
                          color: AppColors.primary)
                      : null,
                  onTap: () async {
                    Navigator.of(sheetContext).pop();
                    if (!active) {
                      await _auth.switchAccount(acc);
                      await DashboardController.shared.reloadForUser();
                      if (mounted) _toast('Beralih ke ${acc.name}.');
                    }
                  },
                );
              }),
              const Divider(),
              ListTile(
                leading: const CircleAvatar(
                  backgroundColor: Color(0xFFE8F3EB),
                  child: Icon(Icons.login_rounded, color: AppColors.primary),
                ),
                title: const Text(
                  'Masuk Akun Lain',
                  style: TextStyle(fontWeight: FontWeight.w700),
                ),
                subtitle: const Text('Gunakan email dan password'),
                onTap: () {
                  Navigator.of(sheetContext).pop();
                  _openChangeAccountDialog();
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _openChangeAccountDialog() async {
    final result = await showDialog<({String email, String password})>(
      context: context,
      builder: (_) => const _ChangeAccountDialog(),
    );

    if (result != null && mounted) {
      final error = await _auth.login(
        email: result.email,
        password: result.password,
      );
      if (!mounted) return;
      if (error != null) {
        _toast(error);
      } else {
        await DashboardController.shared.reloadForUser();
        if (mounted) {
          _toast(
            'Berhasil beralih ke ${_auth.currentAccount?.name ?? 'akun'}.',
          );
        }
      }
    }
  }

  Future<void> _openExportPathDialog() async {
    final defaultPath = await getDefaultExportDirectoryPath();
    if (!mounted) return;

    final result = await showDialog<String?>(
      context: context,
      builder: (_) => _ExportPathDialog(
        initialPath: _controller.exportPath ?? '',
        defaultPath: defaultPath,
      ),
    );

    if (result != null && mounted) {
      await _controller.setExportPath(result);
      if (mounted) {
        _toast(
          _controller.exportPath == null
              ? 'Lokasi export dikembalikan ke default Download.'
              : 'Lokasi export disimpan.',
        );
      }
    }
  }

  Future<void> _confirmLogout() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text(
          'Logout?',
          style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
        ),
        content: const Text(
          'Anda akan keluar dari sesi saat ini dan diarahkan ke halaman Login.',
          style: TextStyle(fontSize: 13),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.danger,
              foregroundColor: Colors.white,
            ),
            child: const Text('Logout'),
          ),
        ],
      ),
    );

    if (confirmed == true && mounted) {
      await _auth.logout();
      if (mounted) {
        context.go(AppRoutes.login);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final cardColor = isDark ? const Color(0xFF1E293B) : Colors.white;
    final borderColor = isDark ? const Color(0xFF334155) : AppColors.border;

    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'Settings',
          style: TextStyle(fontWeight: FontWeight.w800, fontSize: 18),
        ),
        centerTitle: false,
      ),
      body: ListenableBuilder(
        listenable: Listenable.merge([_controller, _auth]),
        builder: (context, _) {
          final account = _auth.currentAccount;
          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
            children: [
              Material(
                color: cardColor,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(20),
                  side: BorderSide(color: borderColor),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Row(
                    children: [
                      Container(
                        width: 52,
                        height: 52,
                        decoration: const BoxDecoration(
                          color: AppColors.primary,
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(
                          Icons.person_outline_rounded,
                          color: Colors.white,
                          size: 28,
                        ),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              account?.name ?? 'User',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              account?.email ?? '',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 12.5,
                                color: isDark
                                    ? const Color(0xFF94A3B8)
                                    : AppColors.textGrey,
                              ),
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        onPressed: _openEditProfileDialog,
                        tooltip: 'Edit Profile',
                        icon: const Icon(Icons.edit_outlined, size: 20),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 18),
              _SectionCard(
                title: 'Akun',
                cardColor: cardColor,
                borderColor: borderColor,
                children: [
                  ListTile(
                    leading: const Icon(Icons.person_outline_rounded),
                    title: const Text('Edit Profile'),
                    subtitle: const Text('Ubah nama dan email akun'),
                    trailing: const Icon(Icons.chevron_right_rounded),
                    onTap: _openEditProfileDialog,
                  ),
                  Divider(height: 1, color: borderColor),
                  ListTile(
                    leading: const Icon(Icons.lock_outline_rounded),
                    title: const Text('Ganti Password'),
                    subtitle: const Text('Perbarui kata sandi akun'),
                    trailing: const Icon(Icons.chevron_right_rounded),
                    onTap: _openChangePasswordDialog,
                  ),
                ],
              ),
              const SizedBox(height: 16),
              _SectionCard(
                title: 'Tampilan',
                cardColor: cardColor,
                borderColor: borderColor,
                children: [
                  SwitchListTile(
                    secondary: Icon(
                      _controller.isDarkMode
                          ? Icons.dark_mode_rounded
                          : Icons.light_mode_outlined,
                    ),
                    title: const Text('Dark Theme'),
                    subtitle: Text(
                      _controller.isDarkMode
                          ? 'Tema gelap aktif'
                          : 'Tema terang aktif',
                    ),
                    activeThumbColor: AppColors.primary,
                    value: _controller.isDarkMode,
                    onChanged: _controller.setDarkMode,
                  ),
                ],
              ),
              const SizedBox(height: 16),
              _SectionCard(
                title: 'Penyimpanan Export',
                cardColor: cardColor,
                borderColor: borderColor,
                children: [
                  ListTile(
                    leading: const Icon(Icons.folder_outlined),
                    title: const Text('Lokasi Export (Report & Analytics)'),
                    subtitle: Text(
                      _controller.exportPath ?? 'Default (Folder Download)',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    trailing: const Icon(Icons.chevron_right_rounded),
                    onTap: _openExportPathDialog,
                  ),
                ],
              ),
              const SizedBox(height: 16),
              _SectionCard(
                title: 'Sesi',
                cardColor: cardColor,
                borderColor: borderColor,
                children: [
                  ListTile(
                    leading: const Icon(Icons.switch_account_outlined),
                    title: const Text('Change Account'),
                    subtitle: const Text('Beralih atau tambah akun lain'),
                    trailing: const Icon(Icons.chevron_right_rounded),
                    onTap: _openChangeAccountSheet,
                  ),
                  Divider(height: 1, color: borderColor),
                  ListTile(
                    leading: const Icon(Icons.logout_rounded,
                        color: AppColors.danger),
                    title: const Text(
                      'Logout',
                      style: TextStyle(
                        color: AppColors.danger,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    subtitle: const Text('Keluar ke halaman login'),
                    onTap: _confirmLogout,
                  ),
                ],
              ),
            ],
          );
        },
      ),
    );
  }
}

class _SectionCard extends StatelessWidget {
  const _SectionCard({
    required this.title,
    required this.cardColor,
    required this.borderColor,
    required this.children,
  });

  final String title;
  final Color cardColor;
  final Color borderColor;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(left: 4, bottom: 8),
          child: Text(
            title,
            style: const TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w700,
              color: AppColors.textGrey,
            ),
          ),
        ),
        Material(
          color: cardColor,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
            side: BorderSide(color: borderColor),
          ),
          clipBehavior: Clip.antiAlias,
          child: Column(children: children),
        ),
      ],
    );
  }
}

class _EditProfileDialog extends StatefulWidget {
  const _EditProfileDialog({
    required this.initialName,
    required this.initialEmail,
  });

  final String initialName;
  final String initialEmail;

  @override
  State<_EditProfileDialog> createState() => _EditProfileDialogState();
}

class _EditProfileDialogState extends State<_EditProfileDialog> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameController;
  late final TextEditingController _emailController;

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(text: widget.initialName);
    _emailController = TextEditingController(text: widget.initialEmail);
  }

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      title: const Text(
        'Edit Profile',
        style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
      ),
      content: Form(
        key: _formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextFormField(
              controller: _nameController,
              decoration: const InputDecoration(
                labelText: 'Nama Lengkap',
                border: OutlineInputBorder(),
              ),
              validator: (v) {
                if (v == null || v.trim().isEmpty) {
                  return 'Nama wajib diisi';
                }
                return null;
              },
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _emailController,
              keyboardType: TextInputType.emailAddress,
              decoration: const InputDecoration(
                labelText: 'Email',
                border: OutlineInputBorder(),
              ),
              validator: (v) {
                final text = v?.trim() ?? '';
                if (text.isEmpty || !text.contains('@')) {
                  return 'Masukkan email yang valid';
                }
                return null;
              },
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Batal'),
        ),
        FilledButton(
          onPressed: () {
            if (_formKey.currentState?.validate() ?? false) {
              Navigator.of(context).pop((
                name: _nameController.text,
                email: _emailController.text,
              ));
            }
          },
          style: FilledButton.styleFrom(backgroundColor: AppColors.primary),
          child: const Text('Simpan'),
        ),
      ],
    );
  }
}

class _ChangePasswordDialog extends StatefulWidget {
  const _ChangePasswordDialog();

  @override
  State<_ChangePasswordDialog> createState() => _ChangePasswordDialogState();
}

class _ChangePasswordDialogState extends State<_ChangePasswordDialog> {
  final _formKey = GlobalKey<FormState>();
  final _currentController = TextEditingController();
  final _nextController = TextEditingController();
  final _confirmController = TextEditingController();
  bool _obscureCurrent = true;
  bool _obscureNext = true;
  bool _obscureConfirm = true;

  @override
  void dispose() {
    _currentController.dispose();
    _nextController.dispose();
    _confirmController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      title: const Text(
        'Ganti Password',
        style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
      ),
      content: Form(
        key: _formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextFormField(
              controller: _currentController,
              obscureText: _obscureCurrent,
              decoration: InputDecoration(
                labelText: 'Password Saat Ini',
                border: const OutlineInputBorder(),
                suffixIcon: IconButton(
                  icon: Icon(_obscureCurrent
                      ? Icons.visibility_off_outlined
                      : Icons.visibility_outlined),
                  onPressed: () =>
                      setState(() => _obscureCurrent = !_obscureCurrent),
                ),
              ),
              validator: (v) => (v == null || v.isEmpty)
                  ? 'Password saat ini wajib diisi'
                  : null,
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _nextController,
              obscureText: _obscureNext,
              decoration: InputDecoration(
                labelText: 'Password Baru',
                border: const OutlineInputBorder(),
                suffixIcon: IconButton(
                  icon: Icon(_obscureNext
                      ? Icons.visibility_off_outlined
                      : Icons.visibility_outlined),
                  onPressed: () =>
                      setState(() => _obscureNext = !_obscureNext),
                ),
              ),
              validator: (v) => (v == null || v.length < 6)
                  ? 'Minimal 6 karakter'
                  : null,
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _confirmController,
              obscureText: _obscureConfirm,
              decoration: InputDecoration(
                labelText: 'Konfirmasi Password Baru',
                border: const OutlineInputBorder(),
                suffixIcon: IconButton(
                  icon: Icon(_obscureConfirm
                      ? Icons.visibility_off_outlined
                      : Icons.visibility_outlined),
                  onPressed: () =>
                      setState(() => _obscureConfirm = !_obscureConfirm),
                ),
              ),
              validator: (v) => v != _nextController.text
                  ? 'Konfirmasi password tidak cocok'
                  : null,
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Batal'),
        ),
        FilledButton(
          onPressed: () {
            if (_formKey.currentState?.validate() ?? false) {
              Navigator.of(context).pop((
                current: _currentController.text,
                next: _nextController.text,
              ));
            }
          },
          style: FilledButton.styleFrom(backgroundColor: AppColors.primary),
          child: const Text('Ubah'),
        ),
      ],
    );
  }
}

class _ChangeAccountDialog extends StatefulWidget {
  const _ChangeAccountDialog();

  @override
  State<_ChangeAccountDialog> createState() => _ChangeAccountDialogState();
}

class _ChangeAccountDialogState extends State<_ChangeAccountDialog> {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  bool _obscurePassword = true;

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      title: const Text(
        'Change Account',
        style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
      ),
      content: Form(
        key: _formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextFormField(
              controller: _emailController,
              keyboardType: TextInputType.emailAddress,
              textInputAction: TextInputAction.next,
              decoration: const InputDecoration(
                labelText: 'Email',
                border: OutlineInputBorder(),
              ),
              validator: (v) {
                final text = v?.trim() ?? '';
                if (text.isEmpty || !text.contains('@')) {
                  return 'Masukkan email yang valid';
                }
                return null;
              },
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _passwordController,
              obscureText: _obscurePassword,
              textInputAction: TextInputAction.done,
              decoration: InputDecoration(
                labelText: 'Password',
                border: const OutlineInputBorder(),
                suffixIcon: IconButton(
                  icon: Icon(_obscurePassword
                      ? Icons.visibility_off_outlined
                      : Icons.visibility_outlined),
                  onPressed: () =>
                      setState(() => _obscurePassword = !_obscurePassword),
                ),
              ),
              validator: (v) =>
                  (v == null || v.isEmpty) ? 'Password wajib diisi' : null,
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Batal'),
        ),
          FilledButton(
            onPressed: () {
              if (_formKey.currentState?.validate() ?? false) {
                Navigator.of(context).pop((
                  email: _emailController.text,
                  password: _passwordController.text,
                ));
              }
            },
            style: FilledButton.styleFrom(backgroundColor: AppColors.primary),
            child: const Text('Masuk'),
          ),
        ],
      );
  }
}

class _ExportPathDialog extends StatefulWidget {
  const _ExportPathDialog({
    required this.initialPath,
    required this.defaultPath,
  });

  final String initialPath;
  final String defaultPath;

  @override
  State<_ExportPathDialog> createState() => _ExportPathDialogState();
}

class _ExportPathDialogState extends State<_ExportPathDialog> {
  late final TextEditingController _pathController;
  bool _picking = false;

  @override
  void initState() {
    super.initState();
    _pathController = TextEditingController(text: widget.initialPath);
  }

  @override
  void dispose() {
    _pathController.dispose();
    super.dispose();
  }

  Future<void> _pickFolderFromDevice() async {
    if (_picking) return;
    if (kIsWeb) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Di browser Web, file export otomatis tersimpan ke folder Download browser.',
          ),
        ),
      );
      return;
    }

    setState(() => _picking = true);
    try {
      final current = _pathController.text.trim();
      final uri = await FilePicker.pickDirectory(
        initialDirectory: current.isNotEmpty ? current : widget.defaultPath,
      );
      if (uri != null && mounted) {
        final resolved = _uriToFolderPath(uri);
        if (resolved.isNotEmpty) {
          setState(() => _pathController.text = resolved);
        }
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Gagal membuka file manager: $e')),
      );
    } finally {
      if (mounted) {
        setState(() => _picking = false);
      }
    }
  }

  String _uriToFolderPath(Uri uri) {
    if (uri.isScheme('file')) {
      return uri.toFilePath();
    }
    // Konversi Android SAF tree URI (primary:...) ke path lokal jika memungkinkan.
    final decoded = Uri.decodeFull(uri.toString());
    const primaryMarker = 'primary:';
    final idx = decoded.lastIndexOf(primaryMarker);
    if (idx >= 0) {
      final relative = decoded.substring(idx + primaryMarker.length);
      return relative.isEmpty
          ? '/storage/emulated/0'
          : '/storage/emulated/0/$relative';
    }
    return uri.toString();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      title: const Text(
        'Lokasi Export',
        style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
      ),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Default: ${widget.defaultPath}',
            style: const TextStyle(fontSize: 11.5, color: AppColors.textGrey),
          ),
          const SizedBox(height: 12),
          OutlinedButton.icon(
            onPressed: _picking ? null : _pickFolderFromDevice,
            icon: _picking
                ? const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.folder_open_rounded, size: 18),
            label: Text(
              _picking ? 'Membuka File Manager...' : 'Pilih dari File Manager',
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
            style: OutlinedButton.styleFrom(
              foregroundColor: AppColors.primary,
              side: const BorderSide(color: AppColors.primary),
              padding: const EdgeInsets.symmetric(vertical: 12),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _pathController,
            decoration: const InputDecoration(
              labelText: 'Path Folder Terpilih',
              hintText: 'Kosongkan untuk pakai folder Download',
              border: OutlineInputBorder(),
            ),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(''),
          child: const Text('Reset Default'),
        ),
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Batal'),
        ),
        FilledButton(
          onPressed: () => Navigator.of(context).pop(_pathController.text),
          style: FilledButton.styleFrom(backgroundColor: AppColors.primary),
          child: const Text('Simpan'),
        ),
      ],
    );
  }
}
